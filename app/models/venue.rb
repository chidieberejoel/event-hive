class Venue < ApplicationRecord
  has_many :events, dependent: :nullify

  validates :name, presence: true, length: { maximum: 255 }
  validates :address, presence: true
  validates :slug, uniqueness: true, allow_blank: true

  validate :coordinates_within_bounds

  before_validation :generate_slug
  before_validation :geocode_address, if: :should_geocode?

  scope :by_city, ->(city) { where(city: city) if city.present? }
  scope :by_venue_type, ->(venue_type) { where(venue_type: venue_type) if venue_type.present? }

  scope :within_radius, ->(lat, lng, radius_km) {
    where(
      "ST_DWithin(
        coordinates,
        ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography,
        ?
      )",
      lng, lat, radius_km * 1000
    )
  }

  def distance_to(lat, lng)
    return nil unless coordinates

    self.class.connection.select_value(
      sanitize_sql_array([
        "SELECT ST_Distance(
          coordinates,
          ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography
        ) / 1000",
        lng, lat
      ])
    )&.to_f&.round(2)
  end

  def full_address
    [address, city, state, postal_code, country].compact.join(", ")
  end

  private

  def should_geocode?
    coordinates.blank? && address.present? && (address_changed? || new_record?)
  end

  def geocode_address
    result = GeocodingService.geocode(full_address)
    return unless result

    self.coordinates = "POINT(#{result[:lng]} #{result[:lat]})"

    if city.blank? && result[:formatted_address].present?
      parse_address_components(result[:formatted_address])
    end
  rescue StandardError => e
    Rails.logger.error("Geocoding failed for venue #{id}: #{e.message}")
    # Don't block save if geocoding fails
    true
  end

  def parse_address_components(formatted_address)
    parts = formatted_address.split(',').map(&:strip)

    if parts.length >= 3
      self.city ||= parts[-3]
      state_zip = parts[-2]&.split(' ')
      self.state ||= state_zip&.first
      self.postal_code ||= state_zip&.last
      self.country ||= parts[-1]
    end
  end

  def generate_slug
    return if slug.present?

    base_slug = name.parameterize
    candidate_slug = base_slug
    counter = 1

    while Venue.exists?(slug: candidate_slug)
      candidate_slug = "#{base_slug}-#{counter}"
      counter += 1
    end

    self.slug = candidate_slug
  end

  def coordinates_within_bounds
    return unless coordinates

    if coordinates.is_a?(String) && coordinates.include?("POINT")
      lng, lat = coordinates.scan(/[-\d.]+/).map(&:to_f)

      unless lat.between?(-90, 90) && lng.between?(-180, 180)
        errors.add(:coordinates, "are outside valid geographic bounds")
      end
    end
  end
end
