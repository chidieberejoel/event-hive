class User < ApplicationRecord
  has_many :event_interactions, dependent: :destroy
  has_many :interested_events, through: :event_interactions, source: :event

  validates :email, presence: true, uniqueness: { case_sensitive: false }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :preferred_radius_km, numericality: { greater_than: 0, less_than_or_equal: 100 }, allow_nil: true

  validate :coordinates_within_bounds

  before_save :normalize_email

  scope :with_email_notifications, -> { where(email_notifications: true) }
  scope :by_notification_frequency, ->(frequency) { where(notification_frequency: frequency) }

  def interested_in?(event)
    event_interactions.exists?(event: event, interaction_type: "interested")
  end

  def mark_as_interested(event)
    event_interactions.find_or_create_by(event: event, interaction_type: "interested")
  end

  def distance_from_home(lat, lng)
    return nil unless home_coordinates

    self.class.connection.select_value(
      sanitize_sql_array([
        "SELECT ST_Distance(
          home_coordinates,
          ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography
        ) / 1000",
        lng, lat
      ])
    )&.to_f&.round(2)
  end

  private

  def normalize_email
    self.email = email.downcase.strip if email.present?
  end

  def coordinates_within_bounds
    return unless home_coordinates

    if home_coordinates.is_a?(String) && home_coordinates.include?("POINT")
      lng, lat = home_coordinates.scan(/[-\d.]+/).map(&:to_f)

      unless lat.between?(-90, 90) && lng.between?(-180, 180)
        errors.add(:home_coordinates, "are outside valid geographic bounds")
      end
    end
  end
end
