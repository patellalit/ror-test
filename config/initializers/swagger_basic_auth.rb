# frozen_string_literal: true

# Protect Swagger UI and OpenAPI YAML with HTTP Basic auth.
class SwaggerBasicAuth
  def initialize(app)
    @app = app
  end

  def call(env)
    return @app.call(env) unless env["PATH_INFO"]&.start_with?("/api-docs")

    auth = Rack::Auth::Basic::Request.new(env)
    if auth.provided? && auth.basic? && valid_credentials?(auth.credentials)
      @app.call(env)
    else
      challenge
    end
  end

  private

  def valid_credentials?(credentials)
    return false if credentials.nil?

    user, password = credentials
    ActiveSupport::SecurityUtils.secure_compare(user.to_s, ENV.fetch("SWAGGER_USER", "swagger")) &&
      ActiveSupport::SecurityUtils.secure_compare(password.to_s, ENV.fetch("SWAGGER_PASSWORD", "swagger"))
  end

  def challenge
    [ 401, { "Content-Type" => "text/plain", "WWW-Authenticate" => 'Basic realm="Swagger"' }, [ "Unauthorized\n" ] ]
  end
end

Rails.application.config.middleware.use SwaggerBasicAuth
