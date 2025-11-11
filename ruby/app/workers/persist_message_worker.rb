# typed: strict
# frozen_string_literal: true

class PersistMessageWorker
  extend T::Sig
  include Sidekiq::Worker

  sidekiq_options retry: 3

  sig { params(application_token: String, chat_number: Integer, message_number: Integer).void }
  def perform(application_token, chat_number, message_number)
    redis_key = "message:#{application_token}:#{chat_number}:#{message_number}"
    message_data = REDIS.hgetall(redis_key)

    return if message_data.empty?

    chat = Chat.find_by(application_token: application_token, number: chat_number)
    return unless chat

    Message.create!(
      application_token: application_token,
      chat_number: chat_number,
      number: message_number,
      body: message_data["body"]
    )

    UpdateMessagesCountWorker.perform_async(application_token, chat_number)
  end
end
