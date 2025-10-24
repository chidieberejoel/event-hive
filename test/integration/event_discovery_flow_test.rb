require "test_helper"

class EventDiscoveryFlowTest < ActionDispatch::IntegrationTest
  def setup
    @nyc_tech = Event.create!(
      title: "NYC Tech Summit 2025",
      description: "Annual technology conference featuring speakers from leading tech companies. Topics include AI, web development, and cloud computing.",
      start_time: 2.weeks.from_now,
      end_time: 2.weeks.from_now + 8.hours,
      source: "manual",
      status: "published",
      category: "technology",
      coordinates: "POINT(-74.0060 40.7128)",
      address: "Manhattan, New York, NY",
      tags: %w[tech ai web-development]
    )

    @nyc_music = Event.create!(
      title: "Jazz Night in Greenwich Village",
      description: "Live jazz performance featuring local musicians in an intimate venue.",
      start_time: 3.days.from_now,
      source: "manual",
      status: "published",
      category: "music",
      coordinates: "POINT(-74.0020 40.7310)",
      address: "Greenwich Village, New York, NY",
      tags: %w[music jazz live-performance]
    )

    @la_tech = Event.create!(
      title: "Silicon Beach Tech Meetup",
      description: "Monthly meetup for tech professionals in the LA area.",
      start_time: 1.week.from_now,
      source: "manual",
      status: "published",
      category: "technology",
      coordinates: "POINT(-118.2437 34.0522)",
      address: "Los Angeles, CA",
      tags: %w[tech networking]
    )

    @past_event = Event.create!(
      title: "Past Conference",
      description: "This event already happened",
      start_time: 1.week.ago,
      source: "manual",
      status: "published",
      category: "technology"
    )
  end

  test "user can discover events near their location" do
    get events_path
    assert_response :success

    get events_path, params: {
      lat: 40.7128,
      lng: -74.0060,
      radius: 50
    }
    assert_response :success

    assert_match @nyc_tech.title, @response.body
    assert_match @nyc_music.title, @response.body
    assert_no_match @la_tech.title, @response.body
  end

  test "user can filter events by category" do
    get events_path
    assert_response :success

    get events_path, params: { category: "technology" }
    assert_response :success

    assert_match @nyc_tech.title, @response.body

    assert_no_match @nyc_music.title, @response.body
  end

  test "user can search for events by text" do
    get events_path
    assert_response :success

    get events_path, params: { query: "Jazz" }
    assert_response :success

    assert_match @nyc_music.title, @response.body

    assert_no_match @la_tech.title, @response.body
  end

  test "user can view event details" do
    get event_path(@nyc_tech)
    assert_response :success

    assert_match @nyc_tech.title, @response.body
    assert_match @nyc_tech.description, @response.body
  end

  test "user sees similar events on event detail page" do
    similar_event = Event.create!(
      title: "Another Tech Meetup",
      description: "More tech discussions",
      start_time: 3.weeks.from_now,
      source: "manual",
      status: "published",
      category: "technology",
      coordinates: "POINT(-74.0060 40.7128)"
    )

    get event_path(@nyc_tech)
    assert_response :success

    assert_match similar_event.title, @response.body
  end

  test "user can combine multiple search filters" do
    get events_path, params: {
      lat: 40.7128,
      lng: -74.0060,
      radius: 50,
      category: "technology",
      time_period: "upcoming"
    }
    assert_response :success

    assert_match @nyc_tech.title, @response.body

    assert_no_match @nyc_music.title, @response.body
    assert_no_match @la_tech.title, @response.body
    assert_no_match @past_event.title, @response.body
  end

  test "API client can fetch events programmatically" do
    get api_v1_events_path
    assert_response :success
    assert_equal "application/json; charset=utf-8", @response.content_type

    json = JSON.parse(@response.body)
    assert json.key?("data")
    assert json["data"].is_a?(Array)
  end

  test "API client can get trending events" do
    user = User.create!(
      email: "test@example.com",
      name: "Test User"
    )

    EventInteraction.create!(
      user: user,
      event: @nyc_tech,
      interaction_type: "interested"
    )

    get trending_api_v1_events_path
    assert_response :success

    json = JSON.parse(@response.body)
    assert json.key?("data")
    assert json.key?("meta")
    assert json["meta"].key?("timeframe")
  end

  test "API client can find nearby events" do
    get nearby_api_v1_events_path, params: {
      lat: 40.7128,
      lng: -74.0060,
      radius: 50
    }
    assert_response :success

    json = JSON.parse(@response.body)
    event_titles = json["data"].map { |e| e.dig("attributes", "title") }

    assert_includes event_titles, @nyc_tech.title
    assert_includes event_titles, @nyc_music.title

    assert_not_includes event_titles, @la_tech.title
  end

  test "complete user journey from search to event details" do
    get root_path
    assert_response :success
    assert_redirected_to events_path

    follow_redirect!
    assert_response :success
    assert_match @nyc_tech.title, @response.body

    get events_path, params: {
      lat: 40.7128,
      lng: -74.0060,
      radius: 25
    }
    assert_response :success

    get event_path(@nyc_tech)
    assert_response :success
    assert_match @nyc_tech.description, @response.body

    assert_response :success
  end

  test "handles edge cases gracefully" do
    get events_path, params: {
      category: "nonexistent-category"
    }
    assert_response :success

    get events_path, params: {
      lat: "invalid",
      lng: "invalid"
    }
    assert_response :success

    get events_path, params: {
      lat: 40.7128,
      lng: -74.0060,
      radius: 0.1,
      category: "technology",
      query: "nonexistent term"
    }
    assert_response :success
  end

  test "pagination works correctly" do
    30.times do |i|
      Event.create!(
        title: "Test Event #{i}",
        description: "Test description",
        start_time: (i + 1).days.from_now,
        source: "manual",
        status: "published"
      )
    end

    get events_path, params: { page: 1 }
    assert_response :success

    get events_path, params: { page: 2 }
    assert_response :success
  end
end
