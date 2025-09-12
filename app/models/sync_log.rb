class SyncLog < ApplicationRecord
  validates :source, presence: true
  validates :started_at, presence: true
  validates :status, inclusion: { in: %w[running success failed] }, allow_nil: true

  scope :by_source, ->(source) { where(source: source) }
  scope :successful, -> { where(status: "success") }
  scope :failed, -> { where(status: "failed") }
  scope :recent, -> { order(started_at: :desc) }

  def duration
    return nil unless started_at && completed_at

    completed_at - started_at
  end

  def success?
    status == "success"
  end

  def failed?
    status == "failed"
  end

  def running?
    status == "running"
  end
end
