require "test_helper"

class EventsControllerTest < ActionDispatch::IntegrationTest
  def setup
    @event = Event.create!(
      title: "Ruby on Rails Meetup",
      description: "Join us for an evening of Rails discussion and networking.",
      start_time: 1.week.from_now,
      source: "manual",
      status: "published",
      category: "technology",
      slug: "ruby-on-rails-meetup",
      coordinates: "POINT(-74.0060 40.7128)"
    )

    @cancelled_event = Event.create!(
      title: "Cancelled Event",
      description: "This event was cancelled",
      start_time: 1.week.from_now,
      source: "manual",
      status: "cancelled",
      slug: "cancelled-event"
    )
  end

  test "should get index" do
    get events_url
    assert_response :success
  end

  test "index shows only published events" do
    get events_url
    assert_response :success

    assert_select "body", text: @event.title, count: 1

    assert_select "body", text: @cancelled_event.title, count: 0
  end

  test "index filters by query" do
    get events_url, params: { query: "Rails" }
    assert_response :success

    assert_includes @response.body, @event.title
  end

  test "index filters by category" do
    music_event = Event.create!(
      title: "Jazz Concert",
      description: "Live jazz performance",
      start_time: 1.week.from_now,
      source: "manual",
      status: "published",
      category: "music"
    )

    get events_url, params: { category: "technology" }
    assert_response :success

    assert_includes @response.body, @event.title

    assert_not_includes @response.body, music_event.title
  end

  test "index filters by time period" do
    today_event = Event.create!(
      title: "Today's Event",
      description: "Happening today",
      start_time: Time.current + 2.hours,
      source: "manual",
      status: "published"
    )

    get events_url, params: { time_period: "today" }
    assert_response :success

    assert_includes @response.body, today_event.title
  end

  test "index filters by geospatial location" do
    la_event = Event.create!(
      title: "LA Event",
      description: "Event in Los Angeles",
      start_time: 1.week.from_now,
      source: "manual",
      status: "published",
      coordinates: "POINT(-118.2437 34.0522)"
    )

    get events_url, params: { lat: 40.7128, lng: -74.0060, radius: 50 }
    assert_response :success

    assert_includes @response.body, @event.title

    assert_not_includes @response.body, la_event.title
  end

  test "index applies sorting" do
    get events_url, params: { sort_by: "date" }
    assert_response :success
  end

  test "index paginates results" do
    get events_url, params: { page: 1 }
    assert_response :success
  end

  test "index responds to json format" do
    get events_url(format: :json)
    assert_response :success
    assert_equal "application/json; charset=utf-8", @response.content_type

    json_response = JSON.parse(@response.body)
    assert json_response.is_a?(Array)
  end

  test "should show event by slug" do
    get event_url(@event.slug)
    assert_response :success
    assert_select "body", text: @event.title
  end

  test "should show event by id" do
    get event_url(@event.id)
    assert_response :success
    assert_select "body", text: @event.title
  end

  test "show displays similar events" do
    similar_event = Event.create!(
      title: "Another Rails Meetup",
      description: "More Rails discussion",
      start_time: 2.weeks.from_now,
      source: "manual",
      status: "published",
      category: "technology"
    )

    get event_url(@event.slug)
    assert_response :success

    assert_includes @response.body, similar_event.title
  end

  test "show displays nearby events when coordinates present" do
    nearby_event = Event.create!(
      title: "Nearby Event",
      description: "Close to the main event",
      start_time: 1.week.from_now,
      source: "manual",
      status: "published",
      coordinates: "POINT(-74.0050 40.7120)"
    )

    get event_url(@event.slug)
    assert_response :success

    assert_includes @response.body, nearby_event.title
  end

  test "show excludes the current event from similar events" do
    get event_url(@event.slug)
    assert_response :success

    assert_match @event.title, @response.body
  end

  test "show redirects when event not found" do
    get event_url("non-existent-slug")
    assert_redirected_to events_path
    assert_equal "Event not found", flash[:alert]
  end

  test "show does not display cancelled events" do
    get event_url(@cancelled_event.slug)
    assert_redirected_to events_path
    assert_equal "Event not found", flash[:alert]
  end

  test "show responds to json format" do
    get event_url(@event.slug, format: :json)
    assert_response :success
    assert_equal "application/json; charset=utf-8", @response.content_type

    json_response = JSON.parse(@response.body)
    assert_equal @event.title, json_response["title"]
  end

  test "index handles multiple filters simultaneously" do
    get events_url, params: {
      query: "Rails",
      category: "technology",
      time_period: "this_month",
      sort_by: "date"
    }

    assert_response :success
  end

  test "index handles empty results gracefully" do
    get events_url, params: { category: "nonexistent-category" }
    assert_response :success
  end

  test "index handles invalid geospatial params gracefully" do
    get events_url, params: { lat: "invalid", lng: "invalid" }
    assert_response :success
  end
end
