class Rack::Attack
  safelist("allow-localhost") do |req|
    req.ip == "127.0.0.1" || req.ip == "::1" if Rails.env.development?
  end

  throttle("req/ip", limit: 100, period: 1.hour) do |req|
    req.ip unless req.path.start_with?("/assets")
  end

  throttle("api/ip", limit: 60, period: 1.hour) do |req|
    req.ip if req.path.start_with?("/api/")
  end

  throttle("req/ip/post", limit: 20, period: 5.minutes) do |req|
    req.ip if req.post?
  end

  # Block requests from known bad actors
  # blocklist('block-bad-ips') do |req|
  #   # Check if IP is in a blocklist
  #   # BadIpList.include?(req.ip)
  # end

  Rack::Attack.throttled_responder = lambda do |request|
    match_data = request.env["rack.attack.match_data"]
    now = match_data[:epoch_time]

    headers = {
      "Content-Type" => "application/json",
      "X-RateLimit-Limit" => match_data[:limit].to_s,
      "X-RateLimit-Remaining" => "0",
      "X-RateLimit-Reset" => (now + (match_data[:period] - now % match_data[:period])).to_s
    }

    [ 429, headers, [ { error: "Rate limit exceeded. Please try again later." }.to_json ] ]
  end

  ActiveSupport::Notifications.subscribe("rack.attack") do |_name, _start, _finish, _request_id, payload|
    req = payload[:request]

    if [ :throttle, :blocklist ].include?(req.env["rack.attack.match_type"])
      Rails.logger.warn(
        "[Rack::Attack] #{req.env['rack.attack.match_type']} " \
        "#{req.env['rack.attack.matched']} " \
        "#{req.ip} #{req.request_method} #{req.fullpath}"
      )
    end
  end
end

Rack::Attack.cache.store = ActiveSupport::Cache::RedisCacheStore.new(
  url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"),
  namespace: "rack_attack"
)

Rails.logger.info("✅ Rack::Attack rate limiting configured")
