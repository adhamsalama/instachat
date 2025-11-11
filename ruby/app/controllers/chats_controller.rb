# typed: strict
# frozen_string_literal: true

class ChatsController < ApplicationController
  extend T::Sig

  # GET /applications/:application_token/chats
  sig { void }
  def index
    # @chats = @application.chats.order(:number)
    @chats = Chat.where(application_token: params[:application_token])
    render json: @chats.map { |chat| chat_json(chat) }
  end

  # GET /applications/:application_token/chats/:number
  sig { void }
  def show
    @chat = Chat.find_by!(application_token: params[:application_token], number: params[:number])
    render json: chat_json(@chat)
  end

  private

  sig { params(chat: Chat).returns(Hash) }
  def chat_json(chat)
    {
      number: chat.number,
      messages_count: chat.messages_count,
      created_at: chat.created_at,
      updated_at: chat.updated_at
    }
  end
end
