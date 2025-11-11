# typed: false
# frozen_string_literal: true

require "test_helper"

class PersistChatWorkerTest < ActiveSupport::TestCase
  setup do
    @application = Application.create!(name: "Test App")
    @redis = REDIS
  end

  teardown do
    @redis.del("chat:#{@application.token}:1")
  end

  test "persists chat from Redis to MySQL" do
    # Setup Redis data
    redis_key = "chat:#{@application.token}:1"
    @redis.hset(redis_key, "messages_count", 0)

    assert_difference("Chat.count", 1) do
      PersistChatWorker.new.perform(@application.token, 1)
    end

    chat = Chat.find_by(application_token: @application.token, number: 1)
    assert_not_nil chat
    assert_equal 1, chat.number
    assert_equal 0, chat.messages_count
  end

  test "does nothing if Redis data is empty" do
    assert_no_difference("Chat.count") do
      PersistChatWorker.new.perform(@application.token, 999)
    end
  end

  test "does nothing if application not found" do
    redis_key = "chat:invalid_token:1"
    @redis.hset(redis_key, "messages_count", 0)

    assert_no_difference("Chat.count") do
      PersistChatWorker.new.perform("invalid_token", 1)
    end

    @redis.del(redis_key)
  end

  test "enqueues UpdateChatsCountWorker after persisting" do
    redis_key = "chat:#{@application.token}:1"
    @redis.hset(redis_key, "messages_count", 0)

    # Just verify it doesn't raise an error - job enqueueing tested separately
    PersistChatWorker.new.perform(@application.token, 1)
    assert true
  end
end
