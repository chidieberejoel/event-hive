require "openai"

OpenAI.configure do |config|
  config.access_token = ENV.fetch("OPENAI_API_KEY", nil)
  config.request_timeout = 120

  if Rails.env.development? || Rails.env.test?
    config.log_errors = true
  end
end

if ENV["OPENAI_API_KEY"].present?
  begin
    client = OpenAI::Client.new
    models = client.models.list

    Rails.logger.info "OpenAI API connected successfully. Available models: #{models['data']&.count || 0}"
  rescue Faraday::UnauthorizedError
    Rails.logger.error "OpenAI API key is invalid"
  rescue StandardError => e
    Rails.logger.warn "OpenAI API connection test failed: #{e.message}"
  end
else
  Rails.logger.warn "OPENAI_API_KEY not set. AI enrichment features will be disabled."
end
