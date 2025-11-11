# typed: false
# frozen_string_literal: true

require "test_helper"

class UpdateChatsCountWorkerTest < ActiveSupport::TestCase
  setup do
    @application = Application.create!(name: "Test App", chats_count: 5)
  end

  test "increments chats_count by 1" do
    UpdateChatsCountWorker.new.perform(@application.token)

    @application.reload
    assert_equal 6, @application.chats_count
  end

  test "increments chats_count multiple times" do
    UpdateChatsCountWorker.new.perform(@application.token)
    UpdateChatsCountWorker.new.perform(@application.token)
    UpdateChatsCountWorker.new.perform(@application.token)

    @application.reload
    assert_equal 8, @application.chats_count
  end

  test "does nothing if application not found" do
    assert_nothing_raised do
      UpdateChatsCountWorker.new.perform("invalid_token")
    end
  end
end
