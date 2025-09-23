class GeocodingService
  GOOGLE_GEOCODE_URL = "https://maps.googleapis.com/maps/api/geocode/json"

  class GeocodingError < StandardError; end
  def self.geocode(address)
    new.geocode(address)
  end

  def self.reverse_geocode(lat, lng)
    new.reverse_geocode(lat, lng)
  end

  def initialize
    @api_key = ENV["GOOGLE_MAPS_API_KEY"]
    validate_api_key!
  end

  def geocode(address)
    return nil if address.blank?

    cache_key = "geocode:#{Digest::MD5.hexdigest(address.downcase)}"
    cached_result = Rails.cache.read(cache_key)
    return cached_result if cached_result

    response = make_request(address: address)
    result = parse_geocode_response(response)

    Rails.cache.write(cache_key, result, expires_in: 30.days) if result

    result
  rescue StandardError => e
    Rails.logger.error("Geocoding failed for '#{address}': #{e.message}")
    nil
  end

  def reverse_geocode(lat, lng)
    return nil unless lat && lng

    cache_key = "reverse_geocode:#{lat},#{lng}"
    cached_result = Rails.cache.read(cache_key)
    return cached_result if cached_result

    response = make_request(latlng: "#{lat},#{lng}")
    result = parse_reverse_geocode_response(response)

    Rails.cache.write(cache_key, result, expires_in: 30.days) if result

    result
  rescue StandardError => e
    Rails.logger.error("Reverse geocoding failed for #{lat},#{lng}: #{e.message}")
    nil
  end

  private

  def validate_api_key!
    return if @api_key.present?

    Rails.logger.warn("Google Maps API key not configured. Geocoding will fail.")
  end

  def make_request(params)
    return mock_response if Rails.env.test? && !ENV["USE_REAL_GEOCODING"]

    raise GeocodingError, "Google Maps API key not configured" unless @api_key

    conn = Faraday.new(url: GOOGLE_GEOCODE_URL) do |f|
      f.request :url_encoded
      f.response :json
      f.adapter Faraday.default_adapter
    end

    response = conn.get do |req|
      req.params = params.merge(key: @api_key)
    end

    handle_response(response)
  end

  def handle_response(response)
    unless response.success?
      raise GeocodingError, "HTTP #{response.status}: #{response.body}"
    end

    body = response.body

    case body["status"]
    when "OK"
      body
    when "ZERO_RESULTS"
      Rails.logger.warn("Geocoding returned zero results")
      nil
    when "OVER_QUERY_LIMIT"
      raise GeocodingError, "Google Maps API quota exceeded"
    when "REQUEST_DENIED"
      raise GeocodingError, "Google Maps API request denied: #{body['error_message']}"
    when "INVALID_REQUEST"
      raise GeocodingError, "Invalid geocoding request"
    else
      raise GeocodingError, "Unknown status: #{body['status']}"
    end
  end

  def parse_geocode_response(response)
    return nil unless response && response["results"]&.any?

    result = response["results"].first
    location = result.dig("geometry", "location")

    return nil unless location

    {
      lat: location["lat"].to_f,
      lng: location["lng"].to_f,
      formatted_address: result["formatted_address"]
    }
  end

  def parse_reverse_geocode_response(response)
    return nil unless response && response["results"]&.any?

    response["results"].first["formatted_address"]
  end

  def mock_response
    {
      "status" => "OK",
      "results" => [
        {
          "formatted_address" => "Times Square, Manhattan, NY 10036, USA",
          "geometry" => {
            "location" => {
              "lat" => 40.758,
              "lng" => -73.9855
            }
          }
        }
      ]
    }
  end
end
