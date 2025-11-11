# typed: false
# frozen_string_literal: true

require "test_helper"

class ApplicationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @application = Application.create!(name: "Test App")
  end

  test "GET /applications returns all applications" do
    get "/applications"
    assert_response :success

    json = JSON.parse(response.body)
    assert json.is_a?(Array)
    assert json.length >= 1
  end

  test "GET /applications/:token returns application" do
    get "/applications/#{@application.token}"
    assert_response :success

    json = JSON.parse(response.body)
    assert_equal @application.token, json["token"]
    assert_equal @application.name, json["name"]
    assert_equal 0, json["chats_count"]
    assert_nil json["id"]
  end

  test "GET /applications/:token returns 404 for invalid token" do
    get "/applications/invalid_token"
    assert_response :not_found
  end

  test "POST /applications creates application" do
    assert_difference("Application.count", 1) do
      post "/applications",
        params: { application: { name: "New App" } },
        as: :json
    end

    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "New App", json["name"]
    assert_not_nil json["token"]
    assert_equal 20, json["token"].length
    assert_equal 0, json["chats_count"]
    assert_nil json["id"]
  end

  test "POST /applications fails without name" do
    assert_no_difference("Application.count") do
      post "/applications",
        params: { application: { name: nil } },
        as: :json
    end

    assert_response :unprocessable_entity
    json = JSON.parse(response.body)
    assert json["errors"].is_a?(Array)
  end

  test "PATCH /applications/:token updates application" do
    patch "/applications/#{@application.token}",
      params: { application: { name: "Updated Name" } },
      as: :json

    assert_response :success
    json = JSON.parse(response.body)
    assert_equal "Updated Name", json["name"]
    assert_equal @application.token, json["token"]
  end

  test "PATCH /applications/:token returns 404 for invalid token" do
    patch "/applications/invalid_token",
      params: { application: { name: "Updated" } },
      as: :json

    assert_response :not_found
  end

  test "response never includes database ID" do
    get "/applications/#{@application.token}"
    json = JSON.parse(response.body)
    assert_nil json["id"]
  end
end
