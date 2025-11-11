# typed: false
# frozen_string_literal: true

require "test_helper"

class MessagesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @application = Application.create!(name: "Test App")
    @chat = Chat.create!(application_token: @application.token, number: 1)
    @message = Message.create!(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 1,
      body: "Test message"
    )
  end

  test "GET /applications/:token/chats/:number/messages returns all messages" do
    Message.create!(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 2,
      body: "Second message"
    )

    get "/applications/#{@application.token}/chats/#{@chat.number}/messages"
    assert_response :success

    json = JSON.parse(response.body)
    assert json.is_a?(Array)
    assert_equal 2, json.length
  end

  test "GET /applications/:token/chats/:number/messages/:number returns message" do
    get "/applications/#{@application.token}/chats/#{@chat.number}/messages/#{@message.number}"
    assert_response :success

    json = JSON.parse(response.body)
    assert_equal @message.number, json["number"]
    assert_equal @message.body, json["body"]
    assert_equal @chat.number, json["chat_number"]
    assert_nil json["id"]
  end

  test "GET returns 404 for invalid message number" do
    get "/applications/#{@application.token}/chats/#{@chat.number}/messages/999"
    assert_response :not_found
  end

  test "PATCH /applications/:token/chats/:number/messages/:number updates message" do
    patch "/applications/#{@application.token}/chats/#{@chat.number}/messages/#{@message.number}",
      params: { body: "Updated body" },
      as: :json

    assert_response :success
    json = JSON.parse(response.body)
    assert_equal "Updated body", json["body"]
    assert_equal @message.number, json["number"]
  end

  test "PATCH returns 404 for invalid message" do
    patch "/applications/#{@application.token}/chats/#{@chat.number}/messages/999",
      params: { body: "Updated" },
      as: :json

    assert_response :not_found
  end

  test "messages are scoped to chat" do
    chat2 = Chat.create!(application_token: @application.token, number: 2)
    Message.create!(
      application_token: @application.token,
      chat_number: chat2.number,
      number: 1,
      body: "Message in chat 2"
    )

    get "/applications/#{@application.token}/chats/#{@chat.number}/messages"
    json = JSON.parse(response.body)
    assert_equal 1, json.length
    assert_equal @message.body, json[0]["body"]
  end

  test "GET /applications/:token/chats/:number/messages/search finds messages" do
    Message.create!(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 2,
      body: "Hello world"
    )
    Message.create!(
      application_token: @application.token,
      chat_number: @chat.number,
      number: 3,
      body: "Goodbye world"
    )

    # Wait for Elasticsearch indexing
    Message.__elasticsearch__.refresh_index!

    get "/applications/#{@application.token}/chats/#{@chat.number}/messages/search?q=world"
    assert_response :success

    json = JSON.parse(response.body)
    assert json.is_a?(Array)
    assert json.length >= 2
  end

  test "search requires query parameter" do
    get "/applications/#{@application.token}/chats/#{@chat.number}/messages/search"
    assert_response :bad_request

    json = JSON.parse(response.body)
    assert json["errors"].is_a?(Array)
  end

  test "search is scoped to specific chat" do
    chat2 = Chat.create!(application_token: @application.token, number: 2)
    Message.create!(
      application_token: @application.token,
      chat_number: chat2.number,
      number: 1,
      body: "searchterm in other chat"
    )

    Message.__elasticsearch__.refresh_index!

    get "/applications/#{@application.token}/chats/#{@chat.number}/messages/search?q=searchterm"
    json = JSON.parse(response.body)

    assert json.is_a?(Array)
    json.each do |msg|
      assert_equal @chat.number, msg["chat_number"]
    end
  end

  test "response never includes database ID" do
    get "/applications/#{@application.token}/chats/#{@chat.number}/messages/#{@message.number}"
    json = JSON.parse(response.body)
    assert_nil json["id"]
  end
end
