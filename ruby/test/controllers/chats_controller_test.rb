# typed: false
# frozen_string_literal: true

require "test_helper"

class ChatsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @application = Application.create!(name: "Test App")
    @chat = Chat.create!(
      application_token: @application.token,
      number: 1,
      messages_count: 0
    )
  end

  test "GET /applications/:token/chats returns all chats" do
    Chat.create!(
      application_token: @application.token,
      number: 2,
      messages_count: 0
    )

    get "/applications/#{@application.token}/chats"
    assert_response :success

    json = JSON.parse(response.body)
    assert json.is_a?(Array)
    assert_equal 2, json.length
  end

  test "GET /applications/:token/chats/:number returns chat" do
    get "/applications/#{@application.token}/chats/#{@chat.number}"
    assert_response :success

    json = JSON.parse(response.body)
    assert_equal @chat.number, json["number"]
    assert_equal 0, json["messages_count"]
    assert_nil json["id"]
    assert_nil json["application_token"]
  end

  test "GET /applications/:token/chats/:number returns 404 for invalid number" do
    get "/applications/#{@application.token}/chats/999"
    assert_response :not_found
  end

  test "GET /applications/:token/chats/:number returns 404 for invalid application" do
    get "/applications/invalid_token/chats/#{@chat.number}"
    assert_response :not_found
  end

  test "chats are scoped to application" do
    app2 = Application.create!(name: "App 2")
    Chat.create!(application_token: app2.token, number: 1)

    get "/applications/#{@application.token}/chats"
    json = JSON.parse(response.body)
    assert_equal 1, json.length
    assert_equal @chat.number, json[0]["number"]
  end

  test "response never includes database ID" do
    get "/applications/#{@application.token}/chats/#{@chat.number}"
    json = JSON.parse(response.body)
    assert_nil json["id"]
  end

  test "response never includes application_token" do
    get "/applications/#{@application.token}/chats/#{@chat.number}"
    json = JSON.parse(response.body)
    assert_nil json["application_token"]
  end
end
