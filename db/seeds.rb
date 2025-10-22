# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

puts "🌱 Seeding database..."

puts "Clearing existing data..."
EventInteraction.destroy_all
Event.destroy_all
Venue.destroy_all
User.destroy_all
SyncLog.destroy_all

puts "Creating venues..."

venues_data = [
  {
    name: "Madison Square Garden",
    address: "4 Pennsylvania Plaza, New York, NY 10001",
    city: "New York",
    state: "NY",
    country: "USA",
    postal_code: "10001",
    coordinates: "POINT(-73.9934 40.7505)", # lng, lat format for PostGIS
    venue_type: "arena",
    capacity: 20000,
    website: "https://www.msg.com",
    amenities: {
      parking: true,
      accessible: true,
      food_vendors: true,
      restrooms: true
    }
  },
  {
    name: "Blue Note Jazz Club",
    address: "131 W 3rd St, New York, NY 10012",
    city: "New York",
    state: "NY",
    country: "USA",
    postal_code: "10012",
    coordinates: "POINT(-74.0020 40.7308)",
    venue_type: "club",
    capacity: 200,
    website: "https://www.bluenote.net",
    amenities: {
      bar: true,
      food_service: true,
      coat_check: true
    }
  },
  {
    name: "Central Park",
    address: "Central Park, New York, NY 10024",
    city: "New York",
    state: "NY",
    country: "USA",
    postal_code: "10024",
    coordinates: "POINT(-73.9654 40.7829)",
    venue_type: "outdoor",
    capacity: 50000,
    amenities: {
      outdoor: true,
      accessible: true,
      restrooms: true
    }
  },
  {
    name: "Brooklyn Steel",
    address: "319 Frost St, Brooklyn, NY 11211",
    city: "Brooklyn",
    state: "NY",
    country: "USA",
    postal_code: "11211",
    coordinates: "POINT(-73.9351 40.7195)",
    venue_type: "concert_hall",
    capacity: 1800,
    website: "https://www.brooklynsteel.com",
    amenities: {
      bar: true,
      coat_check: true,
      accessible: true
    }
  },
  {
    name: "The Apollo Theater",
    address: "253 W 125th St, New York, NY 10027",
    city: "New York",
    state: "NY",
    country: "USA",
    postal_code: "10027",
    coordinates: "POINT(-73.9496 40.8098)",
    venue_type: "theater",
    capacity: 1500,
    website: "https://www.apollotheater.org",
    amenities: {
      historic_venue: true,
      accessible: true,
      gift_shop: true
    }
  }
]

venues = venues_data.map { |data| Venue.create!(data) }
puts "✅ Created #{venues.count} venues"

puts "Creating events..."

events_data = [
  {
    title: "Summer Music Festival 2025",
    description: "Join us for three days of incredible music featuring over 50 artists across multiple stages. Experience diverse genres from rock to electronic in the heart of Central Park.",
    start_time: 3.months.from_now.change(hour: 12),
    end_time: 3.months.from_now.change(hour: 23),
    venue: venues.find { |v| v.name == "Central Park" },
    location_name: "Central Park Great Lawn",
    address: "Central Park, New York, NY 10024",
    coordinates: "POINT(-73.9654 40.7829)",
    category: "music",
    tags: %w[festival outdoor multi-day camping],
    price_range: "$150-350",
    ticket_url: "https://example.com/summer-festival",
    capacity: 50000,
    is_virtual: false,
    status: "published",
    source: "manual"
  },
  {
    title: "Jazz Night: Wynton Marsalis",
    description: "Experience world-class jazz with Wynton Marsalis at the legendary Blue Note. Intimate setting, incredible talent, unforgettable night.",
    start_time: 2.weeks.from_now.change(hour: 20),
    end_time: 2.weeks.from_now.change(hour: 23),
    venue: venues.find { |v| v.name == "Blue Note Jazz Club" },
    location_name: "Blue Note Jazz Club",
    address: "131 W 3rd St, New York, NY 10012",
    coordinates: "POINT(-74.0020 40.7308)",
    category: "music",
    tags: %w[jazz live-music nightlife],
    price_range: "$30-50",
    ticket_url: "https://example.com/blue-note",
    capacity: 200,
    status: "published",
    source: "manual",
    ai_summary: "Acclaimed jazz performance featuring Wynton Marsalis in an intimate Greenwich Village setting.",
    ai_generated_tags: %w[intimate-venue established-artists dinner-show],
    ai_enriched_at: Time.current
  },
  {
    title: "NYC Knicks vs Lakers",
    description: "Witness basketball excellence as the New York Knicks take on the Los Angeles Lakers at Madison Square Garden. Don't miss this epic showdown!",
    start_time: 1.month.from_now.change(hour: 19),
    end_time: 1.month.from_now.change(hour: 22),
    venue: venues.find { |v| v.name == "Madison Square Garden" },
    location_name: "Madison Square Garden",
    address: "4 Pennsylvania Plaza, New York, NY 10001",
    coordinates: "POINT(-73.9934 40.7505)",
    category: "sports",
    tags: %w[basketball nba indoor],
    price_range: "$50-500",
    ticket_url: "https://example.com/knicks",
    capacity: 20000,
    status: "published",
    source: "manual"
  },
  {
    title: "Indie Rock Showcase",
    description: "Discover the next big thing in indie rock at Brooklyn Steel. Three emerging bands, one unforgettable night.",
    start_time: 3.weeks.from_now.change(hour: 20),
    end_time: 3.weeks.from_now.change(hour: 23, min: 30),
    venue: venues.find { |v| v.name == "Brooklyn Steel" },
    location_name: "Brooklyn Steel",
    address: "319 Frost St, Brooklyn, NY 11211",
    coordinates: "POINT(-73.9351 40.7195)",
    category: "music",
    tags: %w[indie rock live-music emerging-artists],
    price_range: "$25-35",
    ticket_url: "https://example.com/brooklyn-steel",
    capacity: 1800,
    status: "published",
    source: "manual"
  },
  {
    title: "Apollo Amateur Night",
    description: "The legendary Amateur Night at the Apollo Theater returns! Witness raw talent and historic performances at this iconic Harlem venue.",
    start_time: 2.months.from_now.change(hour: 19),
    end_time: 2.months.from_now.change(hour: 22),
    venue: venues.find { |v| v.name == "The Apollo Theater" },
    location_name: "The Apollo Theater",
    address: "253 W 125th St, New York, NY 10027",
    coordinates: "POINT(-73.9496 40.8098)",
    category: "arts",
    tags: %w[variety talent-show historic community],
    price_range: "$20-40",
    ticket_url: "https://example.com/apollo",
    capacity: 1500,
    status: "published",
    source: "manual"
  },
  {
    title: "Tech Conference: AI & The Future",
    description: "Join leading AI researchers and practitioners for a day of talks, workshops, and networking. Learn about the latest developments in artificial intelligence.",
    start_time: 6.weeks.from_now.change(hour: 9),
    end_time: 6.weeks.from_now.change(hour: 18),
    venue: venues.find { |v| v.name == "Madison Square Garden" },
    location_name: "Madison Square Garden Conference Center",
    address: "4 Pennsylvania Plaza, New York, NY 10001",
    coordinates: "POINT(-73.9934 40.7505)",
    category: "tech",
    tags: %w[conference ai networking workshops],
    price_range: "$200-500",
    ticket_url: "https://example.com/tech-conf",
    capacity: 5000,
    status: "published",
    source: "manual",
    ai_summary: "Full-day AI conference featuring industry leaders, hands-on workshops, and networking opportunities.",
    ai_generated_tags: %w[professional-development cutting-edge networking],
    ai_enriched_at: Time.current
  },
  {
    title: "Food & Wine Festival",
    description: "Savor the flavors of New York City with over 50 food vendors and wine tastings from around the world. A culinary adventure in Central Park.",
    start_time: 4.months.from_now.change(hour: 11),
    end_time: 4.months.from_now.change(hour: 20),
    venue: venues.find { |v| v.name == "Central Park" },
    location_name: "Central Park Sheep Meadow",
    address: "Central Park, New York, NY 10024",
    coordinates: "POINT(-73.9654 40.7829)",
    category: "food",
    tags: %w[festival outdoor tasting family-friendly],
    price_range: "$75-150",
    ticket_url: "https://example.com/food-fest",
    capacity: 10000,
    status: "published",
    source: "manual"
  }
]

events = events_data.map { |data| Event.create!(data) }
puts "✅ Created #{events.count} events"

puts "Creating users..."

users_data = [
  {
    email: "john.doe@example.com",
    name: "John Doe",
    bio: "Music lover and tech enthusiast",
    preferred_categories: %w[music tech],
    preferred_radius_km: 15,
    home_coordinates: "POINT(-73.9857 40.7484)",
    email_notifications: true,
    notification_frequency: "weekly"
  },
  {
    email: "jane.smith@example.com",
    name: "Jane Smith",
    bio: "Sports fan and foodie",
    preferred_categories: %w[sports food],
    preferred_radius_km: 25,
    home_coordinates: "POINT(-73.9352 40.7306)",
    email_notifications: true,
    notification_frequency: "daily"
  }
]

users = users_data.map { |data| User.create!(data) }
puts "✅ Created #{users.count} users"

puts "Creating event interactions..."

interactions = [
  { user: users[0], event: events[0], interaction_type: "interested" },
  { user: users[0], event: events[1], interaction_type: "interested" },
  { user: users[0], event: events[5], interaction_type: "saved" },
  { user: users[1], event: events[2], interaction_type: "interested" },
  { user: users[1], event: events[6], interaction_type: "interested" }
]

interactions.each { |data| EventInteraction.create!(data) }
puts "✅ Created #{interactions.count} event interactions"

puts "Creating sample sync log..."

SyncLog.create!(
  source: "manual",
  started_at: 1.hour.ago,
  completed_at: 30.minutes.ago,
  events_fetched: events.count,
  events_created: events.count,
  events_updated: 0,
  events_failed: 0,
  status: "success"
)

puts "\n✨ Database seeded successfully!"
puts "\n📊 Summary:"
puts "  Venues: #{Venue.count}"
puts "  Events: #{Event.count}"
puts "  Users: #{User.count}"
puts "  Event Interactions: #{EventInteraction.count}"
puts "  Sync Logs: #{SyncLog.count}"

puts "\n🗺️  Testing PostGIS Queries:"
puts "\n1. Events within 5km of Times Square (40.7484, -73.9857):"
nearby_events = Event.within_radius(40.7484, -73.9857, 5).published
puts "   Found #{nearby_events.count} events"
nearby_events.limit(3).each do |event|
  puts "   - #{event.title} at #{event.venue&.name}"
end

puts "\n2. Nearest 3 events to Brooklyn (40.7306, -73.9352):"
nearest_events = Event.nearest_to(40.7306, -73.9352, 3).published
nearest_events.each do |event|
  distance = event.respond_to?(:distance_km) ? event.distance_km.round(2) : "N/A"
  puts "   - #{event.title} (#{distance}km away)"
end

puts "\n3. Upcoming music events:"
music_events = Event.published.upcoming.by_category("music")
puts "   Found #{music_events.count} music events"

puts "\n✅ All done! You can now run 'rails server' to start the application."
