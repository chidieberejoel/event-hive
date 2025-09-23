# frozen_string_literal: true

module Integrations

  class MeetupClient
    BASE_URL = "https://api.meetup.com"
    DEFAULT_PAGE_SIZE = 50
    MAX_PAGES = 10

    class MeetupError < StandardError; end
    class RateLimitError < MeetupError; end
    class AuthenticationError < MeetupError; end

    def initialize
      @token = ENV["MEETUP_API_TOKEN"]
      @conn = build_connection
    end

    # @param lat [Float] Latitude
    # @param lon [Float] Longitude
    # @param radius [Integer] Search radius in miles
    # @param topic_category [String] Topic category ID
    # @return [Array<Hash>] Array of normalized event hashes
    def fetch_events(lat:, lon:, radius: 25, topic_category: nil)
      validate_token!

      all_events = []
      offset = 0

      loop do
        response = search_events(
          lat: lat,
          lon: lon,
          radius: radius,
          topic_category: topic_category,
          offset: offset
        )

        events = response["events"] || []
        break if events.empty?

        all_events.concat(events.map { |event| normalize_event(event) })

        offset += DEFAULT_PAGE_SIZE
        break if offset >= MAX_PAGES * DEFAULT_PAGE_SIZE

        sleep(0.5)
      end

      all_events
    rescue Faraday::Error => e
      Rails.logger.error("Meetup API request failed: #{e.message}")
      raise MeetupError, "Failed to fetch events: #{e.message}"
    end

    def fetch_event(group_urlname, event_id)
      validate_token!

      response = @conn.get("#{group_urlname}/events/#{event_id}")

      handle_response(response)
      normalize_event(response.body)
    rescue Faraday::Error => e
      Rails.logger.error("Failed to fetch event #{event_id}: #{e.message}")
      raise MeetupError, "Failed to fetch event: #{e.message}"
    end

    private

    def build_connection
      Faraday.new(url: BASE_URL) do |f|
        f.request :authorization, "Bearer", @token
        f.request :url_encoded
        f.response :json
        f.response :raise_error
        f.adapter Faraday.default_adapter
      end
    end

    def validate_token!
      return if @token.present?

      Rails.logger.warn("Meetup API token not configured. Meetup sync will be skipped.")
      raise AuthenticationError, "Meetup API token not configured"
    end

    def search_events(lat:, lon:, radius:, topic_category:, offset:)
      response = @conn.get("find/upcoming_events") do |req|
        req.params["lat"] = lat
        req.params["lon"] = lon
        req.params["radius"] = radius
        req.params["topic_category"] = topic_category if topic_category
        req.params["page"] = DEFAULT_PAGE_SIZE
        req.params["offset"] = offset
      end

      handle_response(response)
      response.body
    end

    def handle_response(response)
      case response.status
      when 200..299
        # Success
      when 401, 403
        raise AuthenticationError, "Meetup authentication failed"
      when 429
        raise RateLimitError, "Meetup rate limit exceeded"
      else
        raise MeetupError, "Meetup API error: #{response.status}"
      end
    end

    def normalize_event(meetup_event)
      group = meetup_event["group"] || {}
      venue = meetup_event["venue"] || {}

      {
        external_id: meetup_event["id"],
        source: "meetup",
        title: meetup_event["name"],
        description: clean_description(meetup_event["description"]),
        start_time: parse_timestamp(meetup_event["time"]),
        end_time: parse_timestamp(meetup_event["time"], meetup_event["duration"]),
        timezone: group["timezone"],
        external_url: meetup_event["link"],
        ticket_url: meetup_event["link"],
        category: map_category(group.dig("category", "name")),
        is_virtual: meetup_event["online_event"] == true,
        capacity: meetup_event["rsvp_limit"],
        price_range: determine_price_range(meetup_event),
        location_name: venue["name"] || "#{group['name']} Meetup",
        address: build_address(venue, group),
        coordinates: extract_coordinates(venue),
        venue_attributes: normalize_venue(venue, group),
        raw_data: meetup_event
      }
    end

    def normalize_venue(venue, group)
      if venue["name"].present?
        {
          name: venue["name"],
          address: build_address(venue, group),
          coordinates: extract_coordinates(venue)
        }
      else
        # Use group location as fallback
        {
          name: "#{group['name']} Meetup Location",
          address: build_address(venue, group),
          coordinates: extract_group_coordinates(group)
        }
      end
    end

    def parse_timestamp(time_ms, duration_ms = nil)
      return nil unless time_ms

      timestamp = Time.at(time_ms / 1000.0).utc

      if duration_ms
        timestamp + (duration_ms / 1000.0)
      else
        timestamp
      end
    rescue ArgumentError => e
      Rails.logger.error("Failed to parse Meetup timestamp: #{e.message}")
      nil
    end

    def build_address(venue, group)
      if venue["address_1"].present?
        parts = [
          venue["address_1"],
          venue["city"],
          venue["state"],
          venue["zip"],
          venue["country"]
        ].compact
        parts.join(", ")
      else
        group["localized_location"]
      end
    end

    def extract_coordinates(venue)
      lat = venue["lat"]
      lon = venue["lon"]

      return nil unless lat && lon

      "POINT(#{lon} #{lat})"
    end

    def extract_group_coordinates(group)
      lat = group["lat"]
      lon = group["lon"]

      return nil unless lat && lon

      "POINT(#{lon} #{lat})"
    end

    def clean_description(description)
      return nil if description.blank?

      description.gsub(/<[^>]*>/, " ")
                 .gsub(/\s+/, " ")
                 .strip
    end

    def map_category(meetup_category)
      return "community" if meetup_category.blank?

      category_mapping = {
        "Arts & Culture" => "arts",
        "Book Clubs" => "education",
        "Career & Business" => "business",
        "Cars & Motorcycles" => "lifestyle",
        "Community & Environment" => "community",
        "Dancing" => "arts",
        "Education & Learning" => "education",
        "Fashion & Beauty" => "lifestyle",
        "Fitness" => "sports",
        "Food & Drink" => "food",
        "Games" => "entertainment",
        "Health & Wellbeing" => "wellness",
        "Hobbies & Crafts" => "lifestyle",
        "Language & Culture" => "education",
        "LGBTQ" => "community",
        "Movements & Politics" => "civic",
        "Movies & Film" => "entertainment",
        "Music" => "music",
        "New Age & Spirituality" => "wellness",
        "Outdoors & Adventure" => "sports",
        "Paranormal" => "lifestyle",
        "Parents & Family" => "family",
        "Pets & Animals" => "lifestyle",
        "Photography" => "arts",
        "Religion & Beliefs" => "community",
        "Sci-Fi & Fantasy" => "entertainment",
        "Singles" => "social",
        "Socializing" => "social",
        "Sports & Recreation" => "sports",
        "Support" => "community",
        "Tech" => "tech",
        "Writing" => "arts"
      }

      category_mapping[meetup_category] || "community"
    end

    def determine_price_range(event)
      fee = event["fee"]

      return "free" if fee.blank? || fee["amount"].to_f.zero?

      amount = fee["amount"].to_f

      case amount
      when 0...10
        "$"
      when 10...30
        "$$"
      when 30...75
        "$$$"
      else
        "$$$$"
      end
    end
  end
end
