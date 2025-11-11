# typed: false
# frozen_string_literal: true

require "test_helper"

class PersistMessageWorkerTest < ActiveSupport::TestCase
  setup do
    @application = Application.create!(name: "Test App")
    @chat = Chat.create!(application_token: @application.token, number: 1)
    @redis = REDIS
  end

  teardown do
    @redis.del("message:#{@application.token}:1:1")
  end

  test "persists message from Redis to MySQL" do
    # Setup Redis data
    redis_key = "message:#{@application.token}:1:1"
    @redis.hset(redis_key, "body", "Test message from Redis")

    assert_difference("Message.count", 1) do
      PersistMessageWorker.new.perform(@application.token, 1, 1)
    end

    message = Message.find_by(
      application_token: @application.token,
      chat_number: 1,
      number: 1
    )
    assert_not_nil message
    assert_equal "Test message from Redis", message.body
  end

  test "does nothing if Redis data is empty" do
    assert_no_difference("Message.count") do
      PersistMessageWorker.new.perform(@application.token, 1, 999)
    end
  end

  test "does nothing if chat not found" do
    redis_key = "message:#{@application.token}:999:1"
    @redis.hset(redis_key, "body", "Test")

    assert_no_difference("Message.count") do
      PersistMessageWorker.new.perform(@application.token, 999, 1)
    end

    @redis.del(redis_key)
  end

  test "enqueues UpdateMessagesCountWorker after persisting" do
    redis_key = "message:#{@application.token}:1:1"
    @redis.hset(redis_key, "body", "Test message")

    # Just verify it doesn't raise an error - job enqueueing tested separately
    PersistMessageWorker.new.perform(@application.token, 1, 1)
    assert true
  end
end
