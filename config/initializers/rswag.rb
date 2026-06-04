# frozen_string_literal: true

Rswag::Api.configure do |c|
  c.openapi_root = Rails.root.join("swagger").to_s
end

Rswag::Ui.configure do |c|
  c.openapi_endpoint "/api-docs/v1/swagger.yaml", "FSM API V1"
  # HTTP Basic for /api-docs is handled by SwaggerBasicAuth (ENV vars), not rswag-ui's
  # built-in basic_auth — enabling it without basic_auth_credentials raises on .values.
end
