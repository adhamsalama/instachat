# typed: false
# frozen_string_literal: true

require "test_helper"

class MessageTest < ActiveSupport::TestCase
  setup do
    @application = Application.create!(name: "Test App")
    @chat = Chat.create!(application_token: @application.token, number: 1)
  end

  test "creates message with valid attributes" do
    message = Message.new(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 1,
      body: "Test message"
    )
    assert message.save
  end

  test "requires application_token" do
    message = Message.new(
      application_token: nil,
      chat_number: @chat.number,
      number: 1,
      body: "Test"
    )
    assert_not message.save
    assert_includes message.errors[:application_token], "can't be blank"
  end

  test "requires chat_number" do
    message = Message.new(
      application_token: @application.token,
      chat_number: nil,
      number: 1,
      body: "Test"
    )
    assert_not message.save
    assert_includes message.errors[:chat_number], "can't be blank"
  end

  test "requires number" do
    message = Message.new(
      application_token: @application.token,
      chat_number: @chat.number,
      number: nil,
      body: "Test"
    )
    assert_not message.save
    assert_includes message.errors[:number], "can't be blank"
  end

  test "requires body" do
    message = Message.new(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 1,
      body: nil
    )
    assert_not message.save
    assert_includes message.errors[:body], "can't be blank"
  end

  test "number must be unique within chat" do
    Message.create!(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 1,
      body: "First message"
    )

    message2 = Message.new(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 1,
      body: "Second message"
    )
    assert_not message2.save
    assert_includes message2.errors[:number], "has already been taken"
  end

  test "same number allowed for different chats" do
    chat2 = Chat.create!(application_token: @application.token, number: 2)

    message1 = Message.create!(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 1,
      body: "Message in chat 1"
    )

    message2 = Message.create!(
      application_token: @application.token,
      chat_number: chat2.number,
      number: 1,
      body: "Message in chat 2"
    )

    assert_equal 1, message1.number
    assert_equal 1, message2.number
    assert_not_equal message1.chat_number, message2.chat_number
  end

  test "same number allowed for different applications" do
    app2 = Application.create!(name: "App 2")
    chat2 = Chat.create!(application_token: app2.token, number: 1)

    message1 = Message.create!(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 1,
      body: "Message in app 1"
    )

    message2 = Message.create!(
      application_token: app2.token,
      chat_number: chat2.number,
      number: 1,
      body: "Message in app 2"
    )

    assert_equal 1, message1.number
    assert_equal 1, message2.number
    assert_not_equal message1.application_token, message2.application_token
  end

  test "to_param returns number as string" do
    message = Message.create!(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 5,
      body: "Test"
    )
    assert_equal "5", message.to_param
  end
end
