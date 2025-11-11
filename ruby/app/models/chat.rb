# typed: strict
# frozen_string_literal: true

class Chat < ApplicationRecord
  extend T::Sig

  validates :application_token, presence: true

  validates :number, presence: true, uniqueness: { scope: :application_token }
  validates :messages_count, presence: true, numericality: { greater_than_or_equal_to: 0 }

  sig { returns(String) }
  def to_param
    number.to_s
  end
end
