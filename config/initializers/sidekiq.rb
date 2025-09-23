redis_config = {
  url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"),
  network_timeout: 5,
  pool_timeout: 5
}

Sidekiq.configure_server do |config|
  config.redis = redis_config
  config.queues = %w[
    high_priority
    default
    low_priority
  ]

  config.concurrency = ENV.fetch("SIDEKIQ_CONCURRENCY", 5).to_i

  config.error_handlers << lambda { |ex, ctx_hash|
    Rails.logger.error("Sidekiq Error: #{ex.message}")
    Rails.logger.error("Context: #{ctx_hash}")
  }

  config.on(:startup) do
    Rails.logger.info "Sidekiq server started"
  end

  config.on(:quiet) do
    Rails.logger.info "Sidekiq server quieting..."
  end

  config.on(:shutdown) do
    Rails.logger.info "Sidekiq server shut down"
  end
end

Sidekiq.configure_client do |config|
  config.redis = redis_config
end

Sidekiq.default_job_options = {
  "backtrace" => true,
  "retry" => 5
}
