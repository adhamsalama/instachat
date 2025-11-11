#!/bin/bash
set -e

echo "🚀 Starting InstaChat application setup..."

# Wait for database to be ready
echo "⏳ Waiting for database connection..."
MAX_RETRIES=30
RETRY_COUNT=0

until bundle exec rails db:version >/dev/null 2>&1; do
  RETRY_COUNT=$((RETRY_COUNT + 1))
  if [ $RETRY_COUNT -ge $MAX_RETRIES ]; then
    echo "❌ Database connection failed after $MAX_RETRIES attempts"
    exit 1
  fi
  echo "   Database not ready yet, waiting... (attempt $RETRY_COUNT/$MAX_RETRIES)"
  sleep 2
done

echo "✅ Database connection established"

# Run migrations and setup only for Rails server, not sidekiq
if [[ "$@" == *"rails server"* ]]; then
  # Run migrations (idempotent - safe to run even if no pending migrations)
  echo "🔧 Running database migrations..."
  bundle exec rails db:migrate
  echo "✅ Migrations completed"

  # Create Elasticsearch index if needed
  echo "🔍 Setting up Elasticsearch index..."
  if bundle exec rails runner 'Message.__elasticsearch__.create_index!' 2>/dev/null; then
    echo "✅ Elasticsearch index created"
  else
    echo "ℹ️  Elasticsearch index already exists or creation skipped"
  fi
elif [[ "$@" == *"sidekiq"* ]]; then
  echo "ℹ️  Sidekiq worker - migrations handled by app service"
else
  echo "ℹ️  Skipping migrations (not Rails server)"
fi

echo "🎉 Setup complete! Starting application..."
echo ""

# Execute the main command (rails server, sidekiq, etc.)
exec "$@"
