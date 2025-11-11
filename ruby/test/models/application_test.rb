# typed: false
# frozen_string_literal: true

require "test_helper"

class ApplicationTest < ActiveSupport::TestCase
  test "creates application with valid attributes" do
    app = Application.new(name: "Test App")
    assert app.save
    assert_not_nil app.token
    assert_equal 20, app.token.length
    assert_equal 0, app.chats_count
  end

  test "requires name" do
    app = Application.new(name: nil)
    assert_not app.save
    assert_includes app.errors[:name], "can't be blank"
  end

  test "generates unique token automatically" do
    app1 = Application.create!(name: "App 1")
    app2 = Application.create!(name: "App 2")
    assert_not_equal app1.token, app2.token
  end

  test "token must be unique" do
    token = "unique123"
    Application.create!(name: "App 1", token: token)

    app2 = Application.new(name: "App 2", token: token)
    assert_not app2.save
    assert_includes app2.errors[:token], "has already been taken"
  end

  test "chats_count defaults to 0" do
    app = Application.create!(name: "Test App")
    assert_equal 0, app.chats_count
  end

  test "chats_count cannot be negative" do
    app = Application.new(name: "Test App", chats_count: -1)
    assert_not app.save
    assert_includes app.errors[:chats_count], "must be greater than or equal to 0"
  end

  test "to_param returns token" do
    app = Application.create!(name: "Test App")
    assert_equal app.token, app.to_param
  end
end