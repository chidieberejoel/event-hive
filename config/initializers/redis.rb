require "redis"
require "connection_pool"

redis_url = ENV.fetch("REDIS_URL", "redis://localhost:6379/0")

# Connection pool for application use (separate from Sidekiq)
REDIS_POOL = ConnectionPool.new(size: 10, timeout: 5) do
  Redis.new(
    url: redis_url,
    timeout: 5,
    reconnect_attempts: 3,
    reconnect_delay: 0.5,
    reconnect_delay_max: 5.0
  )
end

Rails.application.config.cache_store = :redis_cache_store, {
  url: redis_url,
  namespace: "eventhive",
  expires_in: 1.hour,
  pool_size: 5,
  pool_timeout: 5,
  connect_timeout: 1,
  read_timeout: 1,
  write_timeout: 1,
  reconnect_attempts: 3
}

begin
  REDIS_POOL.with { |redis| redis.ping }
  Rails.logger.info "Redis connection successful: #{redis_url}"
rescue Redis::CannotConnectError => e
  Rails.logger.error "Redis connection failed: #{e.message}"
  Rails.logger.warn "Application will start but caching and background jobs may not work"
end
