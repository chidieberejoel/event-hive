class EventSyncJob < ApplicationJob
  queue_as :default
  retry_on StandardError, wait: :exponentially_longer, attempts: 3

  discard_on ActiveRecord::RecordInvalid
  discard_on ArgumentError

  def perform(source, location: nil, radius: 25)
    return unless sync_enabled?(source)

    sync_log = start_sync_log(source)

    begin
      events_data = fetch_events_from_source(source, location, radius)

      sync_log.update!(events_fetched: events_data.count)

      process_events(events_data, source, sync_log)
      complete_sync_log(sync_log, "success")

      Rails.logger.info("#{source.capitalize} sync completed: #{sync_log.events_created} created, #{sync_log.events_updated} updated")
    rescue StandardError => e
      fail_sync_log(sync_log, e)
      Rails.logger.error("#{source.capitalize} sync failed: #{e.message}")
      raise e
    end
  end

  private

  def sync_enabled?(source)
    case source
    when "eventbrite"
      ENV.fetch("ENABLE_EVENTBRITE_SYNC", "true") == "true"
    when "meetup"
      ENV.fetch("ENABLE_MEETUP_SYNC", "false") == "true"
    else
      false
    end
  end

  def start_sync_log(source)
    SyncLog.create!(
      source: source,
      started_at: Time.current,
      status: "running",
      events_fetched: 0,
      events_created: 0,
      events_updated: 0,
      events_failed: 0
    )
  end

  def complete_sync_log(log, status)
    log.update!(
      status: status,
      completed_at: Time.current
    )
  end

  def fail_sync_log(log, error)
    log.update!(
      status: "failed",
      error_message: "#{error.class}: #{error.message}",
      completed_at: Time.current
    )
  end

  def fetch_events_from_source(source, location, radius)
    client = create_client(source)

    case source
    when "eventbrite"
      fetch_from_eventbrite(client, location, radius)
    when "meetup"
      fetch_from_meetup(client, location, radius)
    else
      raise ArgumentError, "Unknown source: #{source}"
    end
  end

  def fetch_from_eventbrite(client, location, radius)
    location ||= "New York, NY"
    radius_str = "#{radius}km"

    client.fetch_events(
      location: location,
      radius: radius_str,
      start_date: Time.current.iso8601
    )
  rescue Integrations::EventbriteClient::AuthenticationError => e
    Rails.logger.error("Eventbrite authentication failed: #{e.message}")
    []
  rescue Integrations::EventbriteClient::RateLimitError => e
    Rails.logger.warn("Eventbrite rate limit hit: #{e.message}")
    sleep(60)
    retry
  end

  def fetch_from_meetup(client, location, radius)
    coords = location_to_coordinates(location) || { lat: 40.7128, lng: -74.0060 }

    client.fetch_events(
      lat: coords[:lat],
      lon: coords[:lng],
      radius: radius
    )
  rescue Integrations::MeetupClient::AuthenticationError => e
    Rails.logger.error("Meetup authentication failed: #{e.message}")
    []
  rescue Integrations::MeetupClient::RateLimitError => e
    Rails.logger.warn("Meetup rate limit hit: #{e.message}")
    sleep(60)
    retry
  end

  def location_to_coordinates(location)
    return nil unless location.present?

    result = GeocodingService.geocode(location)
    return nil unless result

    { lat: result[:lat], lng: result[:lng] }
  rescue StandardError => e
    Rails.logger.error("Geocoding failed for location '#{location}': #{e.message}")
    nil
  end

  def create_client(source)
    case source
    when "eventbrite"
      Integrations::EventbriteClient.new
    when "meetup"
      Integrations::MeetupClient.new
    else
      raise ArgumentError, "Unknown source: #{source}"
    end
  end

  def process_events(events_data, source, sync_log)
    events_data.each do |event_data|
      ProcessEventJob.perform_later(event_data, source, sync_log.id)
    end
  end
end
