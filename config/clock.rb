# frozen_string_literal: true

require "clockwork"
require "active_support/time"

require "./config/boot"
require "./config/environment"

module Clockwork
  error_handler do |error|
    Rails.logger.error("Clockwork error: #{error.message}")
    Rails.logger.error(error.backtrace.join("\n"))
  end

  configure do |config|
    config[:tz] = ENV.fetch("CLOCKWORK_TIMEZONE", "UTC")
    config[:max_threads] = ENV.fetch("CLOCKWORK_MAX_THREADS", "5").to_i
    config[:logger] = Rails.logger
  end

  # TODO; Move the logic of the Clockwork jobs
  # into separate job Service Objects after developments and testing
  # ie So we can only have "every(1.day, EventSyncJob)", etc in the clock file.

  every(1.day, "eventbrite.sync", at: "02:00", tz: "UTC") do
    next unless ENV.fetch("ENABLE_EVENTBRITE_SYNC", "true") == "true"

    Rails.logger.info("⏰ Starting Eventbrite sync job...")

    locations = [
      { location: "New York, NY", radius: 50 },
      { location: "Los Angeles, CA", radius: 50 },
      { location: "Chicago, IL", radius: 50 }
    ]

    locations.each do |config|
      EventSyncJob.perform_later(
        "eventbrite",
        location: config[:location],
        radius: config[:radius]
      )
    end

    Rails.logger.info("Eventbrite sync jobs enqueued")
  end

  every(1.day, "meetup.sync", at: "03:00", tz: "UTC") do
    next unless ENV.fetch("ENABLE_MEETUP_SYNC", "false") == "true"

    Rails.logger.info("Starting Meetup sync job...")

    locations = [
      { lat: 40.7128, lng: -74.0060, name: "NYC" },
      { lat: 34.0522, lng: -118.2437, name: "LA" },
      { lat: 41.8781, lng: -87.6298, name: "Chicago" }
    ]

    locations.each do |config|
      Rails.logger.info("  Syncing Meetup events for #{config[:name]}")
      EventSyncJob.perform_later("meetup", location: nil, radius: 50)
    end

    Rails.logger.info("Meetup sync jobs enqueued")
  end

  every(1.day, "cleanup.daily", at: "04:00", tz: "UTC") do
    Rails.logger.info("⏰ Starting cleanup job...")
    CleanupJob.perform_later
    Rails.logger.info("✅ Cleanup job enqueued")
  end

  every(6.hours, "cache.warm", at: %w[00:00 06:00 12:00 18:00], tz: "UTC") do
    Rails.logger.info("⏰ Warming cache for trending events...")

    begin
      Event.trending(limit: 20)
      Rails.logger.info("✅ Cache warmed successfully")
    rescue StandardError => e
      Rails.logger.error("❌ Cache warming failed: #{e.message}")
    end
  end

  every(12.hours, "ai.enrich_batch", at: %w[01:00 13:00], tz: "UTC") do
    next unless ENV.fetch("ENABLE_AI_ENRICHMENT", "true") == "true"

    Rails.logger.info("⏰ Starting batch AI enrichment...")

    events = Event.published
                  .where("ai_enriched_at IS NULL OR ai_enriched_at < ?", 30.days.ago)
                  .where("description IS NOT NULL")
                  .where("LENGTH(description) > 50")
                  .limit(50)

    count = 0
    events.each do |event|
      AiEnrichmentJob.perform_later(event.id)
      count += 1
    end

    Rails.logger.info("✅ Enqueued #{count} events for AI enrichment")
  end

  every(1.week, "sync_log.summary", at: "Monday 09:00", tz: "UTC") do
    Rails.logger.info("⏰ Generating weekly sync summary...")

    last_week = 1.week.ago..Time.current
    logs = SyncLog.where(created_at: last_week)

    summary = {
      total_syncs: logs.count,
      successful: logs.where(status: "success").count,
      failed: logs.where(status: "failed").count,
      events_created: logs.sum(:events_created),
      events_updated: logs.sum(:events_updated),
      events_failed: logs.sum(:events_failed)
    }

    Rails.logger.info("📊 Weekly Sync Summary:")
    Rails.logger.info("   Total syncs: #{summary[:total_syncs]}")
    Rails.logger.info("   Successful: #{summary[:successful]}")
    Rails.logger.info("   Failed: #{summary[:failed]}")
    Rails.logger.info("   Events created: #{summary[:events_created]}")
    Rails.logger.info("   Events updated: #{summary[:events_updated]}")
    Rails.logger.info("   Events failed: #{summary[:events_failed]}")
  end
end
