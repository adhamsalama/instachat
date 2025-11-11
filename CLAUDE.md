# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

InstaChat is a high-throughput, multi-tenant chat system backend built with Ruby on Rails. The system handles concurrent chat/message creation across multiple servers using Redis for atomic operations and asynchronous MySQL persistence via Sidekiq workers.

**Key Architecture:**

- **Applications**: Top-level entities identified by 20-character hex tokens (no exposed IDs)
- **Chats**: Scoped to applications, identified by sequential numbers (1, 2, 3...)
- **Messages**: Scoped to chats, identified by sequential numbers (1, 2, 3...)
- **Go Service (Bonus)**: High-performance Golang service handles chat/message POST requests via nginx reverse proxy

## Tech Stack

- **Ruby**: 3.3.8
- **Rails**: 7.2+
- **Database**: MySQL 8.0 (with denormalized count columns)
- **Cache/Queue**: Redis 7 (atomic counters, temporary storage, Sidekiq queue)
- **Search**: Elasticsearch 8.11 (message search with partial matching)
- **Workers**: Sidekiq (async persistence and count updates)
- **Type System**: Sorbet (strict typing with runtime checks)
- **Reverse Proxy**: nginx (routes POST /chats and /messages to Go service on port 8080, everything else to Rails on port 3000)

## Development Commands

### Docker (Recommended)

```bash
# Start all services (nginx:80, rails:3000, go:8080, mysql, redis, elasticsearch, sidekiq)
docker compose up --build

# Database setup (first time)
docker compose exec app rails db:create db:migrate

# Create Elasticsearch indices
docker compose exec app rails runner "Message.__elasticsearch__.create_index! force: true"

# Run tests
docker compose exec app rails test

# Run a single test file
docker compose exec app rails test test/models/message_test.rb

# Run Sorbet type checker
docker compose exec app bundle exec srb tc
```

### Manual Setup

```bash
# Install dependencies
bundle install

# Database
rails db:create db:migrate

# Elasticsearch index
rails runner "Message.__elasticsearch__.create_index! force: true"

# Start Sidekiq (separate terminal)
bundle exec sidekiq

# Start Rails server
rails server

# Run tests
rails test
rails test test/models/message_test.rb  # Single file
```

### Sorbet Type Checking

```bash
bundle exec srb tc                # Run type checker
bundle exec tapioca init          # Initialize Sorbet RBI files
bundle exec tapioca gem           # Generate RBI files for gems
```

## Critical Architecture Details

### Sequential Numbering & Race Conditions

The system uses **Redis INCR** for atomic sequential numbering to prevent race conditions across multiple servers:

- **Chat numbering**: `application:{token}:chat_counter`
- **Message numbering**: `chat:{token}:{number}:message_counter`

**Flow (in controllers and Go service):**

1. Redis INCR generates atomic sequential number
2. Data stored temporarily in Redis (1-hour expiry)
3. Immediate response to client with the number
4. Sidekiq worker asynchronously persists to MySQL and Elasticsearch

**Workers:**

- `PersistChatWorker`: Reads from Redis, writes to MySQL
- `PersistMessageWorker`: Reads from Redis, writes to MySQL + Elasticsearch
- `UpdateChatsCountWorker`: Updates `applications.chats_count`
- `UpdateMessagesCountWorker`: Updates `chats.messages_count`

### Database Schema & Indices

**Applications:**

- `token` (unique index) - 20-char hex string, used for routing
- `chats_count` - denormalized count (max 1-hour lag acceptable)

**Chats:**

- Composite unique index: `(application_token, number)`
- `messages_count` - denormalized count (max 1-hour lag acceptable)

**Messages:**

- Composite unique index: `(application_token, chat_number, number)`
- Elasticsearch integration for full-text search

**No foreign key constraints** - uses `application_token` and `chat_number` directly instead of IDs for denormalized performance.

### Go Service Integration

The **bonus feature** Go service (`go-service/`) handles high-throughput POST requests:

- **nginx reverse proxy** on port 80 is the single entry point
- POST `/applications/:token/chats` → Go service (port 8080)
- POST `/applications/:token/chats/:number/messages` → Go service (port 8080)
- All other requests → Rails (port 3000)
- Shares same MySQL, Redis, Elasticsearch instances
- Enqueues jobs to Rails Sidekiq in compatible format
- Zero framework dependencies (uses Go standard library only)

**Client access:** All requests go to `http://localhost` (nginx port 80). Routing is transparent.

## API Endpoints

All endpoints follow RESTful pattern: `/applications/:token/chats/:number/messages/:number`

**Key routes (config/routes.rb):**

- Applications: index, show, create, update (param: `:token`)
- Chats: index, show, create (scoped to application, param: `:number`)
- Messages: index, show, create, update (scoped to chat, param: `:number`)
- Search: `GET /applications/:token/chats/:number/messages/search?q=query`

See `API.md` for detailed endpoint documentation.

## Testing

The test suite uses Rails minitest with comprehensive coverage (63 tests, 144 assertions).

### Running Tests in Docker

**First-time test database setup:**

```bash
# 1. Create test database and grant permissions
docker exec instachat-mysql-1 mysql -u root -proot_password -e "CREATE DATABASE IF NOT EXISTS instachat_test; GRANT ALL PRIVILEGES ON instachat_test.* TO 'instachat_user'@'%'; FLUSH PRIVILEGES;"

# 2. Run test migrations
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails db:migrate"

# 3. Run all tests
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test"
```

**Running tests after setup:**

```bash
# Run all tests (63 tests, 144 assertions)
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test"

# Run specific test file
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test test/models/application_test.rb"
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test test/controllers/messages_controller_test.rb"
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test test/workers/persist_message_worker_test.rb"

# Run tests by category
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test test/models/"
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test test/controllers/"
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test test/workers/"

# Run with verbose output
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test -v"
```

### Running Tests Locally (Without Docker)

```bash
# Setup test database
RAILS_ENV=test rails db:create db:migrate

# Run all tests
RAILS_ENV=test rails test

# Run specific test file
RAILS_ENV=test rails test test/models/application_test.rb

# Run with verbose output
RAILS_ENV=test rails test -v
```

**Test structure:**

- `test/models/` - Model validations and business logic
- `test/controllers/` - API endpoint integration tests
- `test/workers/` - Background job tests (mocked Redis/Sidekiq)
- `test/test_helper.rb` - Shared test configuration

## Type Safety with Sorbet

All Ruby files use Sorbet type annotations:

- `# typed: strict` - Strictest level, requires all signatures
- `extend T::Sig` - Enables signature annotations
- `sig { params(...).returns(...) }` - Method signatures

Run `bundle exec srb tc` before committing changes.

## Common Workflows

### Adding a new endpoint

1. Update `config/routes.rb`
2. Add controller action with Sorbet signatures
3. Add controller test in `test/controllers/`
4. Run `rails test` and `bundle exec srb tc`

### Adding a new worker

1. Create worker in `app/workers/`
2. Add Sorbet signatures (`typed: strict`)
3. Add worker test in `test/workers/`
4. Mock Redis/Sidekiq in tests

### Modifying database schema

1. Create migration: `rails generate migration MigrationName`
2. Run migration: `rails db:migrate`
3. Update schema: `rails db:schema:dump`
4. Test in both Docker and local environments
5. For Elasticsearch changes, recreate index: `rails runner "Message.__elasticsearch__.create_index! force: true"`

## Important Files

- `README.md` - Comprehensive setup and architecture docs
- `go-service/README.md` - Go service documentation
- `docker-compose.yml` - Full stack orchestration
- `nginx/nginx.conf` - Reverse proxy routing rules

## Performance Considerations

- **Minimize MySQL writes during requests**: Use Redis for temporary storage
- **Atomic operations**: Always use Redis INCR for sequential numbering
- **Async persistence**: Queue to Sidekiq, don't block request/response
- **Database indices**: All unique constraints have composite indices for fast lookups
- **Go service**: Use for high-throughput chat/message creation (nginx routes automatically)
