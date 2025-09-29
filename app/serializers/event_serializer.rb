class EventSerializer
  include JSONAPI::Serializer

  set_type :event
  set_id :id

  attributes :title, :description, :slug,
             :start_time, :end_time, :timezone,
             :location_name, :address,
             :category, :tags,
             :price_range, :ticket_url, :external_url,
             :capacity, :is_virtual, :status,
             :created_at, :updated_at

  attribute :ai_summary do |event|
    event.ai_summary
  end

  attribute :ai_generated_tags do |event|
    event.ai_generated_tags
  end

  attribute :formatted_date do |event|
    event.formatted_date_range
  end

  attribute :coordinates do |event|
    next unless event.coordinates

    lng, lat = event.coordinates.to_s.scan(/[-\d.]+/).map(&:to_f)
    { lat: lat, lng: lng }
  end

  attribute :distance_km, if: proc { |event, params|
    event.respond_to?(:distance_km) && params[:include_distance]
  } do |event|
    event.distance_km
  end

  attribute :interaction_count do |event|
    event.interaction_count || 0
  end

  attribute :has_image do |event|
    event.image.attached?
  end

  attribute :image_url, if: proc { |event| event.image.attached? } do |event|
    Rails.application.routes.url_helpers.rails_blob_url(event.image, only_path: false)
  end

  belongs_to :venue, if: proc { |_, params| params[:include_venue] }

  meta do |event, params|
    meta_hash = {
      cached_at: Time.current.iso8601
    }

    if event.respond_to?(:distance_km) && params[:include_distance]
      meta_hash[:distance_km] = event.distance_km
    end

    meta_hash
  end

  link :self do |event|
    Rails.application.routes.url_helpers.api_v1_event_url(event)
  end

  link :web do |event|
    Rails.application.routes.url_helpers.event_url(event)
  end
end
