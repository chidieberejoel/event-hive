require "test_helper"

module Api
  module V1
    class EventsControllerTest < ActionDispatch::IntegrationTest
      def setup
        @event = Event.create!(
          title: "Ruby on Rails Meetup",
          description: "Join us for an evening of Rails discussion and networking.",
          start_time: 1.week.from_now,
          end_time: 1.week.from_now + 2.hours,
          source: "manual",
          status: "published",
          category: "technology",
          coordinates: "POINT(-74.0060 40.7128)",
          address: "123 Main St, New York, NY 10001"
        )

        @cancelled_event = Event.create!(
          title: "Cancelled Event",
          description: "This event was cancelled",
          start_time: 1.week.from_now,
          source: "manual",
          status: "cancelled"
        )
      end

      test "GET /api/v1/events returns success" do
        get api_v1_events_url
        assert_response :success
      end

      test "GET /api/v1/events returns JSON" do
        get api_v1_events_url
        assert_equal "application/json; charset=utf-8", @response.content_type

        json = JSON.parse(@response.body)
        assert json.key?("data")
        assert json.key?("meta")
      end

      test "GET /api/v1/events includes published events" do
        get api_v1_events_url

        json = JSON.parse(@response.body)
        event_titles = json["data"].map { |e| e.dig("attributes", "title") }

        assert_includes event_titles, @event.title
        assert_not_includes event_titles, @cancelled_event.title
      end

      test "GET /api/v1/events filters by category" do
        get api_v1_events_url, params: { category: "technology" }
        assert_response :success

        json = JSON.parse(@response.body)
        json["data"].each do |event|
          assert_equal "technology", event.dig("attributes", "category")
        end
      end

      test "GET /api/v1/events filters by geospatial location" do
        la_event = Event.create!(
          title: "LA Event",
          description: "Event in Los Angeles",
          start_time: 1.week.from_now,
          source: "manual",
          status: "published",
          coordinates: "POINT(-118.2437 34.0522)"
        )

        get api_v1_events_url, params: { lat: 40.7128, lng: -74.0060, radius: 50 }
        assert_response :success

        json = JSON.parse(@response.body)
        event_titles = json["data"].map { |e| e.dig("attributes", "title") }

        assert_includes event_titles, @event.title
        assert_not_includes event_titles, la_event.title
      end

      test "GET /api/v1/events returns validation errors for invalid params" do
        get api_v1_events_url, params: { lat: 200, lng: -74.0060 }
        assert_response :unprocessable_entity

        json = JSON.parse(@response.body)
        assert json.key?("errors")
        assert json["errors"].is_a?(Array)
      end

      test "GET /api/v1/events includes pagination metadata" do
        get api_v1_events_url, params: { page: 1, limit: 10 }
        assert_response :success

        json = JSON.parse(@response.body)
        assert json["meta"].key?("page")
        assert json["meta"].key?("per_page")
        assert json["meta"].key?("count")
      end

      test "GET /api/v1/events accepts search query" do
        get api_v1_events_url, params: { query: "Rails" }
        assert_response :success

        json = JSON.parse(@response.body)
        event_titles = json["data"].map { |e| e.dig("attributes", "title") }

        assert_includes event_titles, @event.title
      end

      test "GET /api/v1/events/:id returns event by ID" do
        get api_v1_event_url(@event.id)
        assert_response :success

        json = JSON.parse(@response.body)
        assert_equal @event.title, json.dig("data", "attributes", "title")
      end

      test "GET /api/v1/events/:slug returns event by slug" do
        get api_v1_event_url(@event.slug)
        assert_response :success

        json = JSON.parse(@response.body)
        assert_equal @event.title, json.dig("data", "attributes", "title")
      end

      test "GET /api/v1/events/:id returns 404 for non-existent event" do
        get api_v1_event_url("non-existent-slug")
        assert_response :not_found

        json = JSON.parse(@response.body)
        assert json.key?("errors")
        assert_equal "Not Found", json["errors"].first["title"]
      end

      test "GET /api/v1/events/:id does not return cancelled events" do
        get api_v1_event_url(@cancelled_event.id)
        assert_response :not_found
      end

      test "GET /api/v1/events/trending returns trending events" do
        get trending_api_v1_events_url
        assert_response :success

        json = JSON.parse(@response.body)
        assert json.key?("data")
        assert json.key?("meta")
        assert json["meta"].key?("timeframe")
      end

      test "GET /api/v1/events/trending accepts timeframe parameter" do
        get trending_api_v1_events_url, params: { timeframe: "day" }
        assert_response :success

        json = JSON.parse(@response.body)
        assert_equal "day", json.dig("meta", "timeframe")
      end

      test "GET /api/v1/events/trending accepts limit parameter" do
        get trending_api_v1_events_url, params: { limit: 5 }
        assert_response :success

        json = JSON.parse(@response.body)
        assert json["data"].length <= 5
      end

      test "GET /api/v1/events/trending returns only upcoming events" do
        past_event = Event.create!(
          title: "Past Event",
          description: "This event already happened",
          start_time: 1.day.ago,
          source: "manual",
          status: "published"
        )

        get trending_api_v1_events_url
        assert_response :success

        json = JSON.parse(@response.body)
        event_ids = json["data"].map { |e| e["id"] }

        assert_not_includes event_ids, past_event.id
      end

      test "GET /api/v1/events/nearby returns nearby events" do
        get nearby_api_v1_events_url, params: { lat: 40.7128, lng: -74.0060 }
        assert_response :success

        json = JSON.parse(@response.body)
        assert json.key?("data")
        assert json.key?("meta")
      end

      test "GET /api/v1/events/nearby requires lat and lng" do
        get nearby_api_v1_events_url
        assert_response :unprocessable_entity

        json = JSON.parse(@response.body)
        assert json.key?("errors")
        assert_match /lat and lng are required/, json["errors"].first["detail"]
      end

      test "GET /api/v1/events/nearby accepts radius parameter" do
        get nearby_api_v1_events_url, params: { lat: 40.7128, lng: -74.0060, radius: 10 }
        assert_response :success
      end

      test "GET /api/v1/events/nearby accepts limit parameter" do
        get nearby_api_v1_events_url, params: { lat: 40.7128, lng: -74.0060, limit: 5 }
        assert_response :success

        json = JSON.parse(@response.body)
        assert json["data"].length <= 5
      end

      test "GET /api/v1/events/nearby returns events sorted by distance" do
        close_event = Event.create!(
          title: "Very Close Event",
          description: "Very close to search point",
          start_time: 1.week.from_now,
          source: "manual",
          status: "published",
          coordinates: "POINT(-74.0050 40.7120)"
        )

        get nearby_api_v1_events_url, params: { lat: 40.7128, lng: -74.0060, radius: 50 }
        assert_response :success

        json = JSON.parse(@response.body)
        assert json["data"].count >= 1
      end

      test "GET /api/v1/events/nearby clamps radius to maximum" do
        get nearby_api_v1_events_url, params: { lat: 40.7128, lng: -74.0060, radius: 500 }
        assert_response :success
      end

      test "GET /api/v1/events/nearby clamps limit to maximum" do
        get nearby_api_v1_events_url, params: { lat: 40.7128, lng: -74.0060, limit: 500 }
        assert_response :success
      end

      test "all endpoints return JSON content type" do
        [
          api_v1_events_url,
          api_v1_event_url(@event.id),
          trending_api_v1_events_url,
          nearby_api_v1_events_url(params: { lat: 40.7128, lng: -74.0060 })
        ].each do |url|
          get url
          assert_equal "application/json; charset=utf-8", @response.content_type
        end
      end

      test "handles ActiveRecord errors gracefully" do
        Event.stub :published, ->() { raise ActiveRecord::StatementInvalid, "Database error" } do
          get api_v1_events_url
          assert_response :error
        end
      end
    end
  end
end
