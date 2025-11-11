# typed: strict
# frozen_string_literal: true

class PersistChatWorker
  extend T::Sig
  include Sidekiq::Worker

  sidekiq_options retry: 3

  sig { params(application_token: String, chat_number: Integer).void }
  def perform(application_token, chat_number)
    # Get chat data from Redis
    redis_key = "chat:#{application_token}:#{chat_number}"
    chat_data = REDIS.hgetall(redis_key)

    return if chat_data.empty?

    application = Application.find_by(token: application_token)
    return unless application

    Chat.create!(
      application_token: application_token,
      number: chat_number,
      messages_count: chat_data["messages_count"].to_i
    )

    UpdateChatsCountWorker.perform_async(application_token)
  end
end
