class CleanupJob < ApplicationJob
  queue_as :low_priority

  discard_on StandardError do |job, error|
    Rails.logger.error("CleanupJob failed: #{error.message}")
  end

  def perform
    Rails.logger.info("🧹 Starting cleanup job...")

    cleanup_old_events
    cleanup_orphaned_venues
    cleanup_old_sync_logs
    cleanup_stale_cache

    Rails.logger.info("Cleanup job completed")
  end

  private

  def cleanup_old_events
    cutoff_date = 90.days.ago

    old_events = Event.where('end_time < ? OR (end_time IS NULL AND start_time < ?)', cutoff_date, cutoff_date)
    count = old_events.count

    if count > 0
      old_events.destroy_all
      Rails.logger.info("Deleted #{count} old events")
    else
      Rails.logger.debug("No old events to delete")
    end
  rescue StandardError => e
    Rails.logger.error("Failed to cleanup old events: #{e.message}")
  end

  def cleanup_orphaned_venues
    orphaned_venues = Venue.where(events_count: 0).where('created_at < ?', 30.days.ago)
    count = orphaned_venues.count

    if count > 0
      orphaned_venues.destroy_all
      Rails.logger.info("Deleted #{count} orphaned venues")
    else
      Rails.logger.debug("No orphaned venues to delete")
    end
  rescue StandardError => e
    Rails.logger.error("Failed to cleanup orphaned venues: #{e.message}")
  end

  def cleanup_old_sync_logs
    cutoff_date = 30.days.ago

    old_logs = SyncLog.where('created_at < ?', cutoff_date)
    count = old_logs.count

    if count > 0
      old_logs.destroy_all
      Rails.logger.info("Deleted #{count} old sync logs")
    else
      Rails.logger.debug("No old sync logs to delete")
    end
  rescue StandardError => e
    Rails.logger.error("Failed to cleanup old sync logs: #{e.message}")
  end

  def cleanup_stale_cache
    # Rails cache cleanup is automatic, but we can force clear specific patterns
    # Clear any cache keys older than 30 days (if using a cache store that supports it)

    # Clear stale geocoding cache (older than 90 days)
    # This is automatic with TTL, but we log it
    Rails.logger.debug("Cache cleanup completed (automatic with TTL)")
  rescue StandardError => e
    Rails.logger.error("Failed to cleanup cache: #{e.message}")
  end
end
