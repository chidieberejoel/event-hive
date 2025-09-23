class Event < ApplicationRecord
  belongs_to :venue, optional: true, counter_cache: true
  has_many :event_interactions, dependent: :destroy
  has_many :interested_users, through: :event_interactions, source: :user
  has_one_attached :image

  validates :title, presence: true, length: { maximum: 255 }
  validates :description, presence: true
  validates :start_time, presence: true
  validates :source, presence: true, inclusion: { in: %w[eventbrite meetup manual] }
  validates :status, presence: true, inclusion: { in: %w[published cancelled postponed draft] }
  validates :external_id, uniqueness: { scope: :source }, allow_nil: true

  validate :coordinates_within_bounds
  validate :end_time_after_start_time

  scope :published, -> { where(status: "published") }
  scope :upcoming, -> { where("start_time > ?", Time.current) }
  scope :past, -> { where("start_time < ?", Time.current) }
  scope :by_category, ->(category) { where(category: category) if category.present? }
  scope :by_tags, ->(tags) { where("tags && ARRAY[?]::varchar[]", Array(tags)) if tags.present? }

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

  scope :nearest_to, ->(lat, lng, limit = 10) {
    select(
      "events.*",
      sanitize_sql_array([
        "ST_Distance(
          coordinates,
          ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography
        ) / 1000 as distance_km",
        lng, lat
      ])
    )
      .order(Arel.sql("distance_km ASC"))
      .limit(limit)
  }

  scope :search_text, ->(query) {
    return all if query.blank?

    where(
      "title ILIKE :query OR description ILIKE :query",
      query: "%#{sanitize_sql_like(query)}%"
    )
  }

  before_validation :geocode_address, if: :should_geocode?
  before_validation :generate_slug
  after_commit :enqueue_ai_enrichment, if: :should_enrich?
  after_commit :clear_caches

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

  def published?
    status == "published"
  end

  def upcoming?
    start_time > Time.current
  end

  def past?
    start_time < Time.current
  end

  def formatted_date_range
    if start_time.to_date == end_time&.to_date
      "#{start_time.strftime('%B %d, %Y')} at #{start_time.strftime('%I:%M %p')}"
    elsif end_time
      "#{start_time.strftime('%B %d')} - #{end_time.strftime('%B %d, %Y')}"
    else
      start_time.strftime("%B %d, %Y at %I:%M %p")
    end
  end

  def self.trending(limit: 20)
    Rails.cache.fetch("events/trending", expires_in: 1.hour) do
      published
        .upcoming
        .where("interaction_count > 0")
        .order(interaction_count: :desc, start_time: :asc)
        .limit(limit)
        .to_a
    end
  end

  private

  def should_geocode?
    coordinates.blank? && address.present? && (address_changed? || new_record?)
  end

  def geocode_address
    result = GeocodingService.geocode(address)
    return unless result

    self.coordinates = "POINT(#{result[:lng]} #{result[:lat]})"
    self.address = result[:formatted_address] if result[:formatted_address].present?
  rescue StandardError => e
    Rails.logger.error("Geocoding failed for event #{id}: #{e.message}")
    # Don't block save if geocoding fails
    true
  end

  def generate_slug
    return if slug.present?

    base_slug = title.parameterize
    candidate_slug = base_slug
    counter = 1

    while Event.exists?(slug: candidate_slug)
      candidate_slug = "#{base_slug}-#{counter}"
      counter += 1
    end

    self.slug = candidate_slug
  end

  def should_enrich?
    return false unless persisted?
    return false unless ENV.fetch("ENABLE_AI_ENRICHMENT", "true") == "true"

    (saved_change_to_description? || saved_change_to_title?) &&
      (ai_enriched_at.nil? || ai_enriched_at < 7.days.ago)
  end

  def enqueue_ai_enrichment
    AiEnrichmentJob.perform_later(id)
  rescue StandardError => e
    Rails.logger.error("Failed to enqueue AI enrichment for event #{id}: #{e.message}")
  end

  def clear_caches
    Rails.cache.delete("events/trending")
    Rails.cache.delete("event/#{id}")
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

  def end_time_after_start_time
    return unless start_time && end_time

    if end_time < start_time
      errors.add(:end_time, "must be after start time")
    end
  end
end
