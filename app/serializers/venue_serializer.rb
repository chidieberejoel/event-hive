class VenueSerializer
  include JSONAPI::Serializer

  set_type :venue
  set_id :id

  attributes :name, :slug, :description,
             :address, :city, :state, :country, :postal_code,
             :venue_type, :capacity, :amenities,
             :website, :phone,
             :events_count,
             :created_at, :updated_at

  attribute :full_address do |venue|
    venue.full_address
  end

  attribute :coordinates do |venue|
    next unless venue.coordinates

    lng, lat = venue.coordinates.to_s.scan(/[-\d.]+/).map(&:to_f)
    { lat: lat, lng: lng }
  end

  attribute :distance_km, if: proc { |venue, params|
    venue.respond_to?(:distance_km) && params[:include_distance]
  } do |venue|
    venue.distance_km
  end

  has_many :events, if: proc { |_, params| params[:include_events] }

  link :self do |venue|
    Rails.application.routes.url_helpers.api_v1_venue_url(venue)
  end
end
