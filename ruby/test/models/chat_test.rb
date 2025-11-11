# typed: false
# frozen_string_literal: true

require "test_helper"

class ChatTest < ActiveSupport::TestCase
  setup do
    @application = Application.create!(name: "Test App")
  end

  test "creates chat with valid attributes" do
    chat = Chat.new(
      application_token: @application.token,
      number: 1,
      messages_count: 0
    )
    assert chat.save
  end

  test "requires application_token" do
    chat = Chat.new(number: 1, application_token: nil)
    assert_not chat.save
    assert_includes chat.errors[:application_token], "can't be blank"
  end

  test "requires number" do
    chat = Chat.new(application_token: @application.token, number: nil)
    assert_not chat.save
    assert_includes chat.errors[:number], "can't be blank"
  end

  test "number must be unique within application" do
    Chat.create!(application_token: @application.token, number: 1)

    chat2 = Chat.new(application_token: @application.token, number: 1)
    assert_not chat2.save
    assert_includes chat2.errors[:number], "has already been taken"
  end

  test "same number allowed for different applications" do
    app2 = Application.create!(name: "App 2")

    chat1 = Chat.create!(application_token: @application.token, number: 1)
    chat2 = Chat.create!(application_token: app2.token, number: 1)

    assert_equal 1, chat1.number
    assert_equal 1, chat2.number
    assert_not_equal chat1.application_token, chat2.application_token
  end

  test "messages_count defaults to 0" do
    chat = Chat.create!(application_token: @application.token, number: 1)
    assert_equal 0, chat.messages_count
  end

  test "messages_count cannot be negative" do
    chat = Chat.new(
      application_token: @application.token,
      number: 1,
      messages_count: -1
    )
    assert_not chat.save
    assert_includes chat.errors[:messages_count], "must be greater than or equal to 0"
  end

  test "to_param returns number as string" do
    chat = Chat.create!(application_token: @application.token, number: 5)
    assert_equal "5", chat.to_param
  end
end
