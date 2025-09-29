module Api
  module V1
    class BaseController < ApplicationController
      skip_before_action :verify_authenticity_token
      before_action :set_default_format

      rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
      rescue_from ActionController::ParameterMissing, with: :render_bad_request
      rescue_from ActiveRecord::RecordInvalid, with: :render_unprocessable_entity

      private

      def set_default_format
        request.format = :json
      end

      def render_not_found(exception)
        render json: {
          errors: [ {
            title: "Not Found",
            detail: exception.message,
            status: 404
          } ]
        }, status: :not_found
      end

      def render_bad_request(exception)
        render json: {
          errors: [ {
            title: "Bad Request",
            detail: exception.message,
            status: 400
          } ]
        }, status: :bad_request
      end

      def render_unprocessable_entity(exception)
        render json: {
          errors: [ {
            title: "Unprocessable Entity",
            detail: exception.message,
            status: 422
          } ]
        }, status: :unprocessable_entity
      end

      def render_error(message, status = :unprocessable_entity)
        render json: {
          errors: [ {
            title: "Error",
            detail: message,
            status: Rack::Utils.status_code(status)
          } ]
        }, status: status
      end
    end
  end
end
