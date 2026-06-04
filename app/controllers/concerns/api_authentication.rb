# frozen_string_literal: true

module ApiAuthentication
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_api_token!
  end

  private

  def authenticate_api_token!
    token = request.headers["Authorization"]&.delete_prefix("Bearer ")&.strip
    expected = ENV.fetch("API_TOKEN", nil)

    return if expected.present? && ActiveSupport::SecurityUtils.secure_compare(token.to_s, expected)

    render json: { error: "Unauthorized" }, status: :unauthorized
  end
end
