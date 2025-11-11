# typed: strict
# frozen_string_literal: true

class UpdateMessagesCountWorker
  extend T::Sig
  include Sidekiq::Worker

  sidekiq_options retry: 3

  sig { params(application_token: String, chat_number: Integer).void }
  def perform(application_token, chat_number)
    Chat.where(application_token: application_token, number: chat_number)
      .update_all("messages_count = messages_count + 1")
  end
end
