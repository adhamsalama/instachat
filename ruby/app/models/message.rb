# typed: strict
# frozen_string_literal: true

class Message < ApplicationRecord
  extend T::Sig
  include Elasticsearch::Model
  include Elasticsearch::Model::Callbacks

  validates :application_token, presence: true
  validates :chat_number, presence: true

  validates :number, presence: true, uniqueness: { scope: [ :application_token, :chat_number ] }
  validates :body, presence: true

  # Elasticsearch settings
  settings index: { number_of_shards: 1, number_of_replicas: 0 } do
    mappings dynamic: "false" do
      indexes :body, type: :text, analyzer: :standard
      indexes :chat_number, type: :integer
      indexes :number, type: :integer
      indexes :application_token, type: :keyword
    end
  end

  sig { returns(String) }
  def to_param
    number.to_s
  end
end
