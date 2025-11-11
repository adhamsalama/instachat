ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Disable parallel testing to avoid database connection issues
    # parallelize(workers: :number_of_processors)

    # We don't use fixtures - tests create their own data
    # fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end
