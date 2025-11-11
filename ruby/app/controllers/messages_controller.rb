# typed: strict
# frozen_string_literal: true

class MessagesController < ApplicationController
  extend T::Sig

  # GET /applications/:application_token/chats/:chat_number/messages
  sig { void }
  def index
    # @messages = @chat.messages.order(:number)
    @messages = Message.where(application_token: params[:application_token], chat_number: params[:chat_number]).order(:number)
    render json: @messages.map { |message| message_json(message) }
  end

  # GET /applications/:application_token/chats/:chat_number/messages/:number
  sig { void }
  def show
    @message = Message.find_by!(application_token: params[:application_token], chat_number: params[:chat_number], number: params[:number])
    render json: message_json(@message)
  end

  # PATCH/PUT /applications/:application_token/chats/:chat_number/messages/:number
  sig { void }
  def update
    @message = Message.find_by!(application_token: params[:application_token], chat_number: params[:chat_number], number: params[:number])
    if @message.update(body: params[:body])
      render json: message_json(@message)
    else
      render json: { errors: @message.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # GET /applications/:application_token/chats/:chat_number/messages/search
  sig { void }
  def search
    query = params[:q]

    if query.blank?
      render json: { errors: [ "Query parameter 'q' is required" ] }, status: :bad_request
      return
    end

    # Search using Elasticsearch
    search_results = Message.search({
      query: {
        bool: {
          must: [
            { match: { body: query } },
            { term: { application_token: params[:application_token] } },
            { term: { chat_number: params[:chat_number] } }
          ]
        }
      }
    })

    messages = search_results.records.to_a
    render json: messages.map { |message| message_json(message) }
  end

  private

  sig { returns(ActionController::Parameters) }
  def message_params
    params.require(:message).permit(:body)
  end

  sig { params(message: Message).returns(Hash) }
  def message_json(message)
    {
      number: message.number,
      chat_number: message.chat_number,
      body: message.body,
      created_at: message.created_at,
      updated_at: message.updated_at
    }
  end
end
