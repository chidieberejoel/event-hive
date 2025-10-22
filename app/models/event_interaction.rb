class EventInteraction < ApplicationRecord
  belongs_to :user
  belongs_to :event, counter_cache: :interaction_count

  validates :interaction_type, presence: true
  validates :interaction_type, inclusion: { in: %w[saved interested attended dismissed] }
  validates :user_id, uniqueness: { scope: [ :event_id, :interaction_type ] }

  scope :by_type, ->(type) { where(interaction_type: type) }
  scope :interested, -> { where(interaction_type: "interested") }
  scope :attended, -> { where(interaction_type: "attended") }
  scope :saved, -> { where(interaction_type: "saved") }
end
