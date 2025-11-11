# typed: strict
# frozen_string_literal: true

class ApplicationsController < ApplicationController
  extend T::Sig

  before_action :set_application, only: [ :show, :update ]

  # GET /applications
  sig { void }
  def index
    @applications = Application.all
    render json: @applications.map { |app| application_json(app) }
  end

  # GET /applications/:token
  sig { void }
  def show
    render json: application_json(@application)
  end

  # POST /applications
  sig { void }
  def create
    @application = Application.new(application_params)

    if @application.save
      render json: application_json(@application), status: :created
    else
      render json: { errors: @application.errors.full_messages }, status: :unprocessable_entity
    end
  end

  # PATCH/PUT /applications/:token
  sig { void }
  def update
    if @application.update(application_params)
      render json: application_json(@application)
    else
      render json: { errors: @application.errors.full_messages }, status: :unprocessable_entity
    end
  end

  private

  sig { void }
  def set_application
    @application = T.let(Application.find_by!(token: params[:token]), T.nilable(Application))
  end

  sig { returns(ActionController::Parameters) }
  def application_params
    params.require(:application).permit(:name)
  end

  sig { params(application: Application).returns(Hash) }
  def application_json(application)
    {
      token: application.token,
      name: application.name,
      chats_count: application.chats_count,
      created_at: application.created_at,
      updated_at: application.updated_at
    }
  end
end
