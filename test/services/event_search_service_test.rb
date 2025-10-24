require "test_helper"

class EventSearchServiceTest < ActiveSupport::TestCase
  def setup
    @nyc_event = Event.create!(
      title: "NYC Tech Meetup",
      description: "Technology meetup in New York City",
      start_time: 1.day.from_now,
      source: "manual",
      status: "published",
      category: "technology",
      coordinates: "POINT(-74.0060 40.7128)",
      tags: %w[tech networking]
    )

    @la_event = Event.create!(
      title: "LA Music Festival",
      description: "Music festival in Los Angeles",
      start_time: 2.days.from_now,
      source: "manual",
      status: "published",
      category: "music",
      coordinates: "POINT(-118.2437 34.0522)",
      tags: %w[music festival]
    )

    @past_event = Event.create!(
      title: "Past Event",
      description: "This event already happened",
      start_time: 1.day.ago,
      source: "manual",
      status: "published",
      category: "technology",
      coordinates: "POINT(-74.0060 40.7128)"
    )
  end

  test "validates geospatial params require both lat and lng" do
    service = EventSearchService.new(lat: 40.7128)

    assert_not service.valid?
    assert_includes service.errors, "Both latitude and longitude are required for geospatial search"
  end

  test "validates latitude is within bounds" do
    service = EventSearchService.new(lat: 100, lng: -74.0060)

    assert_not service.valid?
    assert_includes service.errors, "Latitude must be between -90 and 90"
  end

  test "validates longitude is within bounds" do
    service = EventSearchService.new(lat: 40.7128, lng: 200)

    assert_not service.valid?
    assert_includes service.errors, "Longitude must be between -180 and 180"
  end

  test "validates radius is within limits" do
    service = EventSearchService.new(lat: 40.7128, lng: -74.0060, radius: 150)

    assert_not service.valid?
    assert_includes service.errors, "Radius must be between 1 and 100 km"
  end

  test "validates end_date is after start_date" do
    service = EventSearchService.new(
      start_date: "2025-12-31",
      end_date: "2025-01-01"
    )

    assert_not service.valid?
    assert_includes service.errors, "End date must be after start date"
  end

  test "searches without filters returns all published events" do
    service = EventSearchService.new({})
    results = service.search

    assert results.count >= 2
    assert_includes results, @nyc_event
    assert_includes results, @la_event
  end

  test "searches by geospatial location" do
    service = EventSearchService.new(
      lat: 40.7128,
      lng: -74.0060,
      radius: 50
    )

    results = service.search

    assert_includes results, @nyc_event
    assert_not_includes results, @la_event
  end

  test "searches by category" do
    service = EventSearchService.new(category: "technology")
    results = service.search

    results.each do |event|
      assert_equal "technology", event.category
    end
  end

  test "searches by tags" do
    service = EventSearchService.new(tags: ["tech"])
    results = service.search

    assert_includes results, @nyc_event
    assert_not_includes results, @la_event
  end

  test "searches by text query" do
    service = EventSearchService.new(query: "Music Festival")
    results = service.search

    assert_includes results, @la_event
    assert_not_includes results, @nyc_event
  end

  test "searches by time period - upcoming" do
    service = EventSearchService.new(time_period: "upcoming")
    results = service.search

    assert_includes results, @nyc_event
    assert_includes results, @la_event
    assert_not_includes results, @past_event
  end

  test "searches by time period - past" do
    service = EventSearchService.new(time_period: "past")
    results = service.search

    assert_includes results, @past_event
    assert_not_includes results, @nyc_event
    assert_not_includes results, @la_event
  end

  test "searches by time period - this_week" do
    this_week_event = Event.create!(
      title: "This Week Event",
      description: "Event happening this week",
      start_time: Time.current.beginning_of_week + 2.days,
      source: "manual",
      status: "published"
    )

    service = EventSearchService.new(time_period: "this_week")
    results = service.search

    if this_week_event.start_time.between?(Time.current.beginning_of_week, Time.current.end_of_week)
      assert_includes results, this_week_event
    end
  end

  test "searches by date range" do
    tomorrow = 1.day.from_now.to_date

    service = EventSearchService.new(
      start_date: tomorrow.to_s,
      end_date: tomorrow.to_s
    )

    results = service.search

    assert_includes results, @nyc_event
  end

  test "sorts by date ascending" do
    service = EventSearchService.new(sort_by: "date_asc")
    results = service.search.to_a

    assert_equal @nyc_event, results.first
  end

  test "sorts by distance when geospatial params provided" do
    closer_event = Event.create!(
      title: "Closer Event",
      description: "Even closer to search point",
      start_time: 1.day.from_now,
      source: "manual",
      status: "published",
      coordinates: "POINT(-74.0000 40.7100)"
    )

    service = EventSearchService.new(
      lat: 40.7100,
      lng: -74.0000,
      radius: 50,
      sort_by: "distance"
    )

    results = service.search.to_a

    assert results.index(closer_event) < results.index(@nyc_event) if results.include?(closer_event) && results.include?(@nyc_event)
  end

  test "applies pagination" do
    service = EventSearchService.new(limit: 1, page: 1)
    results = service.search

    assert_equal 1, results.length
  end

  test "returns empty result set for invalid params" do
    service = EventSearchService.new(lat: 200, lng: -74.0060)
    results = service.search

    assert_equal 0, results.count
  end

  test "combines multiple filters" do
    service = EventSearchService.new(
      lat: 40.7128,
      lng: -74.0060,
      radius: 50,
      category: "technology",
      time_period: "upcoming"
    )

    results = service.search

    assert_includes results, @nyc_event
    assert_not_includes results, @la_event
    assert_not_includes results, @past_event

    results.each do |event|
      assert_equal "technology", event.category
      assert event.upcoming?
    end
  end

  test "uses default radius when not specified" do
    service = EventSearchService.new(lat: 40.7128, lng: -74.0060)
    results = service.search

    assert_includes results, @nyc_event
  end

  test "clamps radius to maximum" do
    service = EventSearchService.new(
      lat: 40.7128,
      lng: -74.0060,
      radius: 500
    )

    assert_nothing_raised do
      service.search
    end
  end

  test "handles nil params gracefully" do
    service = EventSearchService.new(nil)

    assert_nothing_raised do
      results = service.search
      assert results.is_a?(ActiveRecord::Relation)
    end
  end

  test "handles empty hash params" do
    service = EventSearchService.new({})

    assert service.valid?
    assert_nothing_raised do
      results = service.search
      assert results.is_a?(ActiveRecord::Relation)
    end
  end
end
