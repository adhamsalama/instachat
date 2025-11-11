# InstaChat Go Service

High-performance Golang service for handling chat and message creation endpoints in the InstaChat chat system.

## Overview

This service implements the **bonus feature** from `DESCRIPTION.md`, providing a Go-based alternative to the Rails endpoints for creating chats and messages. It's designed for high throughput and minimal latency.

### Architecture

- **Language**: Go 1.21+
- **Framework**: Standard library `net/http` only (zero framework dependencies)
- **Database**: MySQL (read-only, for validation)
- **Cache/Queue**: Redis (for atomic counters, temporary storage, and Sidekiq job queuing)
- **Integration**: Works alongside Rails app, shares same MySQL/Redis instances
- **Reverse Proxy**: nginx routes POST requests for chat/message creation to Go service, all other requests to Rails
- **Single Entry Point**: Clients use http://localhost - routing is transparent

### Key Features

- **Zero framework overhead**: Uses only Go standard library for HTTP routing
- **Atomic sequential numbering**: Redis INCR for race-condition-free number generation
- **Async persistence**: Jobs queued to Rails Sidekiq workers (PersistChatWorker, PersistMessageWorker)
- **Minimal database writes**: All persistence happens asynchronously via background workers
- **High performance**: Designed to handle high request volumes across multiple servers

## API Endpoints

### Create Chat

```
POST /applications/:token/chats
```

Creates a new chat for the specified application.

**Response:**

```json
{
  "number": 1,
  "messages_count": 0
}
```

**Status Codes:**

- `201 Created`: Chat created successfully
- `404 Not Found`: Application not found
- `500 Internal Server Error`: Server error

### Create Message

```
POST /applications/:token/chats/:number/messages
```

Creates a new message in the specified chat.

**Request Body:**

```json
{
  "body": "Message content here"
}
```

**Response:**

```json
{
  "number": 1,
  "chat_number": 1,
  "body": "Message content here"
}
```

**Status Codes:**

- `201 Created`: Message created successfully
- `400 Bad Request`: Invalid request body or missing body field
- `404 Not Found`: Application or chat not found
- `500 Internal Server Error`: Server error

### Health Check

```
GET /health
```

Returns service health status.

**Response:**

```json
{
  "status": "ok"
}
```

## Running the Service

### With Docker Compose (Recommended)

The Go service is integrated into the main `docker-compose.yml` with nginx reverse proxy:

```bash
# Start all services (nginx, rails, go-service, mysql, redis, elasticsearch, sidekiq)
docker compose up

# Access all APIs through single entry point
# http://localhost
#
# nginx automatically routes:
# - POST /applications/:token/chats → Go service (port 8080)
# - POST /applications/:token/chats/:number/messages → Go service (port 8080)
# - All other requests → Rails (port 3000)
```

**Note**: Rails (3000) and Go service (8080) ports are not exposed externally - all traffic goes through nginx on port 80.

### Standalone (Development)

```bash
# Install dependencies
cd go-service
go mod download

# Set environment variables
export DATABASE_HOST=localhost
export DATABASE_USER=instachat_user
export DATABASE_PASSWORD=instachat_password
export DATABASE_NAME=instachat_development
export REDIS_URL=redis://localhost:6379/0
export PORT=8080

# Run the service
go run .
```

## Environment Variables

| Variable            | Description          | Default                    |
| ------------------- | -------------------- | -------------------------- |
| `DATABASE_HOST`     | MySQL host           | `localhost:3306`           |
| `DATABASE_USER`     | MySQL user           | `root`                     |
| `DATABASE_PASSWORD` | MySQL password       | (empty)                    |
| `DATABASE_NAME`     | MySQL database name  | `instachat_development`    |
| `REDIS_URL`         | Redis connection URL | `redis://localhost:6379/0` |
| `PORT`              | HTTP server port     | `8080`                     |

## How It Works

### Sequential Numbering with Redis INCR

The service uses Redis `INCR` command for atomic sequential numbering:

```
chat_number = REDIS.INCR("application:{token}:chat_counter")
message_number = REDIS.INCR("chat:{token}:{number}:message_counter")
```

This ensures:

- **Thread-safe**: Multiple servers can create chats/messages concurrently
- **No race conditions**: Redis INCR is atomic
- **Consistent numbering**: Sequential numbers without gaps

### Temporary Storage in Redis

Created entities are stored temporarily in Redis with 1-hour expiry:

```
REDIS.HSET("chat:{token}:{number}", "messages_count", 0)
REDIS.EXPIRE("chat:{token}:{number}", 3600)
```

This allows:

- **Immediate response**: No waiting for database writes
- **Validation**: Later requests can check if chat exists in Redis
- **Auto-cleanup**: Redis handles cleanup after persistence

### Async Persistence via Sidekiq

Background jobs are enqueued to Rails Sidekiq workers:

```
PersistChatWorker.perform_async(application_token, chat_number)
PersistMessageWorker.perform_async(application_token, chat_number, message_number)
```

The Rails workers:

- Read data from Redis
- Write to MySQL
- Update Elasticsearch (for messages)
- Trigger count update workers

## Building

### Docker Build

```bash
docker build -t instachat-go-service .
```

### Local Build

```bash
go build -o go-service
./go-service
```

## Testing

### Manual Testing with curl

Create a chat (automatically routed to Go service by nginx):

```bash
curl -X POST http://localhost/applications/YOUR_TOKEN/chats
```

Create a message (automatically routed to Go service by nginx):

```bash
curl -X POST http://localhost/applications/YOUR_TOKEN/chats/1/messages \
  -H "Content-Type: application/json" \
  -d '{"body": "Hello from Go service!"}'
```

Check health:

```bash
curl http://localhost/health
```

**Note**: All requests go through nginx on port 80. nginx transparently routes POST chat/message creation to Go service.

## Dependencies

- `github.com/redis/go-redis/v9` - Redis client
- `github.com/go-sql-driver/mysql` - MySQL driver

No HTTP framework dependencies - uses standard library only!

## Performance Considerations

- **Connection Pooling**: MySQL connection pool configured (max 25 open, 5 idle)
- **Minimal Database Reads**: Only validates application/chat existence
- **No Blocking Operations**: All persistence is async
- **Low Memory Footprint**: Compiled binary is ~10MB
- **Fast Startup**: Service starts in <1 second

## Integration with Rails

The Go service integrates seamlessly with the Rails application:

1. **Shared Database**: Reads from same MySQL for validation
2. **Shared Redis**: Uses same Redis instance for counters and queues
3. **Sidekiq Integration**: Enqueues jobs in Sidekiq-compatible format
4. **Same API Contract**: Returns identical JSON responses as Rails endpoints

## Port Allocation

- **nginx (Reverse Proxy)**: Port 80 - **Single entry point for all API requests**
- **Rails App**: Port 3000 (internal only, not exposed)
- **Go Service**: Port 8080 (internal only, not exposed)
- **MySQL**: Port 3306
- **Redis**: Port 6379
- **Elasticsearch**: Port 9200
- **Sidekiq Web UI**: http://localhost/sidekiq

All API clients should use **http://localhost** (port 80). nginx intelligently routes requests to the appropriate backend service.
