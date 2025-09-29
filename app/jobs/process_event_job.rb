class ProcessEventJob < ApplicationJob
  queue_as :high_priority

  retry_on ActiveRecord::Deadlocked, wait: 5.seconds, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform(event_data, source, sync_log_id = nil)
    event = find_or_initialize_event(event_data, source)
    venue = find_or_create_venue(event_data[:venue_attributes]) if event_data[:venue_attributes].present?

    event.venue = venue if venue
    event.assign_attributes(
      title: event_data[:title],
      description: event_data[:description],
      start_time: event_data[:start_time],
      end_time: event_data[:end_time],
      timezone: event_data[:timezone],
      location_name: event_data[:location_name],
      address: event_data[:address],
      coordinates: event_data[:coordinates],
      external_url: event_data[:external_url],
      ticket_url: event_data[:ticket_url],
      category: event_data[:category],
      tags: event_data[:tags] || [],
      price_range: event_data[:price_range],
      capacity: event_data[:capacity],
      is_virtual: event_data[:is_virtual] || false,
      status: "published"
    )

    is_new_record = event.new_record?

    if event.save
      increment_sync_counter(sync_log_id, is_new_record ? :events_created : :events_updated)

      if is_new_record || event.ai_enriched_at.nil? || event.ai_enriched_at < 30.days.ago
        AiEnrichmentJob.perform_later(event.id)
      end

      Rails.logger.debug("Processed event: #{event.title} (#{source})")
    else
      increment_sync_counter(sync_log_id, :events_failed)
      Rails.logger.error("Failed to save event: #{event.errors.full_messages.join(', ')}")
    end
  rescue StandardError => e
    increment_sync_counter(sync_log_id, :events_failed)
    Rails.logger.error("Error processing event: #{e.message}")
    Rails.logger.error(e.backtrace.first(5).join("\n"))
  end

  private

  def find_or_initialize_event(event_data, source)
    Event.find_or_initialize_by(
      external_id: event_data[:external_id],
      source: source
    )
  end

  def find_or_create_venue(venue_attributes)
    return nil if venue_attributes[:name].blank?

    venue = Venue.find_by(
      name: venue_attributes[:name],
      address: venue_attributes[:address]
    )

    return venue if venue

    venue = Venue.new(venue_attributes)
    if venue.save
      Rails.logger.debug("Created venue: #{venue.name}")
      venue
    else
      Rails.logger.error("Failed to create venue: #{venue.errors.full_messages.join(', ')}")
      nil
    end
  rescue StandardError => e
    Rails.logger.error("Error creating venue: #{e.message}")
    nil
  end

  def increment_sync_counter(sync_log_id, counter)
    return unless sync_log_id

    sync_log = SyncLog.find_by(id: sync_log_id)
    sync_log&.increment!(counter)
  rescue StandardError => e
    Rails.logger.error("Failed to update sync log: #{e.message}")
  end
end
