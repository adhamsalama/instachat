# InstaChat

A high-throughput, multi-tenant chat system API.

## Prerequisites

- Docker and Docker Compose

## Running the Application

### 1. Start all services

```bash
docker compose up --build
```

This will start:

- Rails API server (accessible via nginx on port 80)
- Go service (high-performance POST handler)
- MySQL database
- Redis cache
- Elasticsearch search engine
- Sidekiq background workers
- Nginx reverse proxy

The database will be automatically created and migrated on first startup.

### 2. Access the API

The API is now available at `http://localhost`

## Running Tests

### First-time test setup:

```bash
# Create test database
docker exec instachat-mysql-1 mysql -u root -proot_password -e "CREATE DATABASE IF NOT EXISTS instachat_test; GRANT ALL PRIVILEGES ON instachat_test.* TO 'instachat_user'@'%'; FLUSH PRIVILEGES;"

# Run migrations
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails db:migrate"
```

### Run tests:

```bash
# Run all tests
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test"

# Run specific test file
docker exec instachat-app-1 sh -c "RAILS_ENV=test rails test test/controllers/messages_controller_test.rb"
```

## API Documentation

Import `InstaChat.postman_collection.json` into Postman for API testing.

The Postman collection includes:

- All API endpoints with example requests
- Auto-capture of tokens and IDs (applicationToken, chatNumber, messageNumber)
- Pre-configured variables for easy testing

## Stopping the Application

```bash
docker compose down
```

Co-authored with Claude Code.
