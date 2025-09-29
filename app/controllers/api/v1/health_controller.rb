module Api
  module V1
    class HealthController < Api::V1::BaseController
      # GET /api/v1/health
      def show
        health_status = {
          status: "ok",
          timestamp: Time.current.iso8601,
          services: {
            database: check_database,
            redis: check_redis,
            sidekiq: check_sidekiq
          },
          version: {
            api: "v1",
            rails: Rails.version,
            ruby: RUBY_VERSION
          }
        }

        all_healthy = health_status[:services].values.all? { |s| s[:status] == "healthy" }
        health_status[:status] = all_healthy ? "healthy" : "degraded"

        status_code = all_healthy ? :ok : :service_unavailable

        render json: health_status, status: status_code
      end

      private

      def check_database
        ActiveRecord::Base.connection.execute("SELECT 1")
        { status: "healthy", latency_ms: measure_latency { ActiveRecord::Base.connection.execute("SELECT 1") } }
      rescue StandardError => e
        { status: "unhealthy", error: e.message }
      end

      def check_redis
        redis = Redis.new(url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"))
        redis.ping
        { status: "healthy", latency_ms: measure_latency { redis.ping } }
      rescue StandardError => e
        { status: "unhealthy", error: e.message }
      end

      def check_sidekiq
        stats = Sidekiq::Stats.new
        {
          status: "healthy",
          queues: stats.queues,
          processed: stats.processed,
          failed: stats.failed,
          workers: stats.workers_size
        }
      rescue StandardError => e
        { status: "unknown", error: e.message }
      end

      def measure_latency
        start = Time.now
        yield
        ((Time.now - start) * 1000).round(2)
      end
    end
  end
end
