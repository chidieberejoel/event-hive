# frozen_string_literal: true

module Integrations
  class EventbriteClient
    BASE_URL = "https://www.eventbriteapi.com/v3"
    DEFAULT_PAGE_SIZE = 50
    MAX_PAGES = 10

    class EventbriteError < StandardError; end
    class RateLimitError < EventbriteError; end
    class AuthenticationError < EventbriteError; end

    def initialize
      @token = ENV["EVENTBRITE_API_TOKEN"]
      @conn = build_connection
    end

    # @param location [String] Location string (e.g., "New York, NY")
    # @param radius [String] Search radius (e.g., "25km")
    # @param start_date [String] Start date in ISO format
    # @param categories [Array<String>] Category IDs to filter
    # @return [Array<Hash>] Array of normalized event hashes
    def fetch_events(location: nil, radius: "25km", start_date: nil, categories: nil)
      validate_token!

      all_events = []
      page = 1

      loop do
        response = search_events(
          location: location,
          radius: radius,
          start_date: start_date,
          categories: categories,
          page: page
        )

        events = response["events"] || []
        break if events.empty?

        all_events.concat(events.map { |event| normalize_event(event) })

        pagination = response["pagination"] || {}
        break if pagination["has_more_items"] == false
        break if page >= MAX_PAGES

        page += 1
      end

      all_events
    rescue Faraday::Error => e
      Rails.logger.error("Eventbrite API request failed: #{e.message}")
      raise EventbriteError, "Failed to fetch events: #{e.message}"
    end

    def fetch_event(event_id)
      validate_token!

      response = @conn.get("events/#{event_id}/") do |req|
        req.params["expand"] = "venue,category"
      end

      handle_response(response)
      normalize_event(response.body)
    rescue Faraday::Error => e
      Rails.logger.error("Failed to fetch event #{event_id}: #{e.message}")
      raise EventbriteError, "Failed to fetch event: #{e.message}"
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

      raise AuthenticationError, "Eventbrite API token not configured"
    end

    def search_events(location:, radius:, start_date:, categories:, page:)
      response = @conn.get("events/search/") do |req|
        req.params["location.address"] = location if location
        req.params["location.within"] = radius if radius
        req.params["start_date.range_start"] = start_date if start_date
        req.params["categories"] = categories.join(",") if categories&.any?
        req.params["page"] = page
        req.params["page_size"] = DEFAULT_PAGE_SIZE
        req.params["expand"] = "venue,category"
        req.params["sort_by"] = "date"
      end

      handle_response(response)
      response.body
    end

    def handle_response(response)
      case response.status
      when 200..299
        # Success
      when 401, 403
        raise AuthenticationError, "Eventbrite authentication failed"
      when 429
        raise RateLimitError, "Eventbrite rate limit exceeded"
      else
        raise EventbriteError, "Eventbrite API error: #{response.status}"
      end
    end

    def normalize_event(eventbrite_event)
      venue = eventbrite_event["venue"] || {}
      category = eventbrite_event["category"] || {}

      {
        external_id: eventbrite_event["id"],
        source: "eventbrite",
        title: eventbrite_event.dig("name", "text"),
        description: clean_description(eventbrite_event.dig("description", "text")),
        start_time: parse_datetime(eventbrite_event["start"]),
        end_time: parse_datetime(eventbrite_event["end"]),
        timezone: eventbrite_event.dig("start", "timezone"),
        external_url: eventbrite_event["url"],
        ticket_url: eventbrite_event["url"],
        category: map_category(category["name"]),
        is_virtual: eventbrite_event["online_event"] == true,
        capacity: eventbrite_event["capacity"],
        price_range: determine_price_range(eventbrite_event),
        location_name: venue["name"],
        address: build_address(venue),
        coordinates: extract_coordinates(venue),
        venue_attributes: normalize_venue(venue),
        raw_data: eventbrite_event # Store for debugging
      }
    end

    def normalize_venue(venue)
      return nil if venue.blank? || venue["name"].blank?

      {
        name: venue["name"],
        address: build_address(venue),
        coordinates: extract_coordinates(venue)
      }
    end

    def parse_datetime(datetime_hash)
      return nil unless datetime_hash && datetime_hash["utc"]

      Time.zone.parse(datetime_hash["utc"])
    rescue ArgumentError => e
      Rails.logger.error("Failed to parse Eventbrite datetime: #{e.message}")
      nil
    end

    def build_address(venue)
      address = venue.dig("address", "localized_address_display")
      return address if address.present?

      parts = [
        venue.dig("address", "address_1"),
        venue.dig("address", "city"),
        venue.dig("address", "region"),
        venue.dig("address", "postal_code"),
        venue.dig("address", "country")
      ].compact

      parts.join(", ").presence
    end

    def extract_coordinates(venue)
      lat = venue.dig("latitude")
      lng = venue.dig("longitude")

      return nil unless lat && lng

      "POINT(#{lng} #{lat})"
    end

    def clean_description(description)
      return nil if description.blank?

      description.gsub(/<[^>]*>/, " ")
                 .gsub(/\s+/, " ")
                 .strip
    end

    def map_category(eventbrite_category)
      return "other" if eventbrite_category.blank?

      category_mapping = {
        "Music" => "music",
        "Food & Drink" => "food",
        "Sports & Fitness" => "sports",
        "Business & Professional" => "business",
        "Film, Media & Entertainment" => "entertainment",
        "Performing & Visual Arts" => "arts",
        "Fashion & Beauty" => "lifestyle",
        "Health & Wellness" => "wellness",
        "Science & Technology" => "tech",
        "Charity & Causes" => "community",
        "Religion & Spirituality" => "community",
        "Family & Education" => "education",
        "Seasonal & Holiday" => "seasonal",
        "Government & Politics" => "civic",
        "Community & Culture" => "community",
        "Hobbies & Special Interest" => "lifestyle",
        "Other" => "other"
      }

      category_mapping[eventbrite_category] || "other"
    end

    def determine_price_range(event)
      is_free = event["is_free"] == true
      return "free" if is_free

      # Eventbrite doesn't always provide price info in search results
      # Default to paid if not free
      "paid"
    end
  end
end
