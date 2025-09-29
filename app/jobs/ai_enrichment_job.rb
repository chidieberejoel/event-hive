class AiEnrichmentJob < ApplicationJob
  queue_as :low_priority
  retry_on OpenAI::Error, wait: :exponentially_longer, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform(event_id)
    return unless enrichment_enabled?

    event = Event.find(event_id)
    if event.ai_enriched_at.present? && event.ai_enriched_at > 7.days.ago
      Rails.logger.debug("Skipping AI enrichment for event #{event.id} (recently enriched)")
      return
    end

    if event.description.blank? || event.description.length < 50
      Rails.logger.debug("Skipping AI enrichment for event #{event.id} (insufficient description)")
      return
    end

    Rails.logger.info("Starting AI enrichment for event: #{event.title}")

    result = AiEnrichmentService.enrich(event)
    event.update!(
      ai_generated_tags: result[:tags],
      ai_summary: result[:summary],
      ai_enriched_at: Time.current
    )

    Rails.logger.info("AI enrichment completed for event: #{event.title}")
    Rails.logger.debug("Tags: #{result[:tags].join(', ')}")
    Rails.logger.debug("Summary: #{result[:summary][0..100]}...")

  rescue OpenAI::Error => e
    Rails.logger.error("OpenAI API error for event #{event_id}: #{e.message}")

    fallback_enrich(event)

    raise e
  rescue StandardError => e
    Rails.logger.error("AI enrichment failed for event #{event_id}: #{e.message}")
    Rails.logger.error(e.backtrace.first(5).join("\n"))

    fallback_enrich(event)
  end

  private

  def enrichment_enabled?
    ENV.fetch("ENABLE_AI_ENRICHMENT", "true") == "true"
  end

  def fallback_enrich(event)
    service = AiEnrichmentService.new(event)

    result = {
      tags: service.send(:fallback_tags),
      summary: service.send(:fallback_summary)
    }

    event.update(
      ai_generated_tags: result[:tags],
      ai_summary: result[:summary],
      ai_enriched_at: Time.current
    )

    Rails.logger.info("Used fallback enrichment for event: #{event.title}")
  rescue StandardError => e
    Rails.logger.error("Fallback enrichment failed: #{e.message}")
  end
end
