# typed: false
# frozen_string_literal: true

require "test_helper"

class UpdateMessagesCountWorkerTest < ActiveSupport::TestCase
  setup do
    @application = Application.create!(name: "Test App")
    @chat = Chat.create!(
      application_token: @application.token,
      number: 1,
      messages_count: 10
    )
  end

  test "increments messages_count by 1" do
    UpdateMessagesCountWorker.new.perform(@application.token, @chat.number)

    @chat.reload
    assert_equal 11, @chat.messages_count
  end

  test "increments messages_count multiple times" do
    UpdateMessagesCountWorker.new.perform(@application.token, @chat.number)
    UpdateMessagesCountWorker.new.perform(@application.token, @chat.number)
    UpdateMessagesCountWorker.new.perform(@application.token, @chat.number)

    @chat.reload
    assert_equal 13, @chat.messages_count
  end

  test "does nothing if chat not found" do
    assert_nothing_raised do
      UpdateMessagesCountWorker.new.perform(@application.token, 999)
    end
  end
end
