# # typed: strict
# frozen_string_literal: true

class UpdateChatsCountWorker
  extend T::Sig
  include Sidekiq::Worker

  sidekiq_options retry: 3

  sig { params(application_token: String).void }
  def perform(application_token)
    Application.where(token: application_token)
      .update_all("chats_count = chats_count + 1")
  end
end
