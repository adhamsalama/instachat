# typed: strict
# frozen_string_literal: true

class Application < ApplicationRecord
  extend T::Sig

  validates :name, presence: true
  validates :token, presence: true, uniqueness: true
  validates :chats_count, presence: true, numericality: { greater_than_or_equal_to: 0 }

  before_validation :generate_token, on: :create

  sig { returns(String) }
  def to_param
    token
  end

  private

  sig { void }
  def generate_token
    self.token ||= SecureRandom.hex(10)
  end
end
