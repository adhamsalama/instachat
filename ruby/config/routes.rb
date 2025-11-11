# typed: strict
# frozen_string_literal: true

Rails.application.routes.draw do
  # Health check
  get "up" => "rails/health#show", as: :rails_health_check

  # Applications
  resources :applications, param: :token, except: [:destroy] do
    # Chats scoped to application
    resources :chats, param: :number, except: [:destroy, :update] do
      # Messages scoped to chat
      resources :messages, param: :number, except: [:destroy] do
        # Search messages within a specific chat
        collection do
          get :search
        end
      end
    end
  end

  # Mount Sidekiq web UI (optional, for monitoring)
  require 'sidekiq/web'
  mount Sidekiq::Web => '/sidekiq'
end
