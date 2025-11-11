FROM ruby:3.3.8

# Install dependencies
RUN apt-get update -qq && apt-get install -y \
  build-essential \
  default-libmysqlclient-dev \
  curl \
  && rm -rf /var/lib/apt/lists/*

# Set working directory
WORKDIR /app

# Install gems
COPY Gemfile Gemfile.lock ./
RUN bundle install

# Copy application code
COPY . .

# Copy and setup entrypoint script
COPY docker-entrypoint.sh /app/docker-entrypoint.sh
RUN chmod +x /app/docker-entrypoint.sh

# Expose port
EXPOSE 3000

# Use entrypoint for automatic migrations
ENTRYPOINT ["/app/docker-entrypoint.sh"]

# Default command (can be overridden in docker compose)
CMD ["bundle", "exec", "rails", "server", "-b", "0.0.0.0"]
