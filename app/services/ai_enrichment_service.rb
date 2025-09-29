# frozen_string_literal: true

class AiEnrichmentService
  MAX_DESCRIPTION_LENGTH = 4000
  CACHE_DURATION = 7.days

  class AiEnrichmentError < StandardError; end

  def self.enrich(event)
    new(event).enrich
  end

  def initialize(event)
    @event = event
    @client = initialize_client
  end

  def enrich
    return cached_result if cached_result.present?

    validate_event!

    result = {
      tags: generate_tags,
      summary: generate_summary
    }

    cache_result(result)
    result
  rescue OpenAI::Error => e
    Rails.logger.error("OpenAI API error for event #{@event.id}: #{e.message}")
    handle_api_error(e)
  rescue StandardError => e
    Rails.logger.error("AI enrichment failed for event #{@event.id}: #{e.message}")
    default_result
  end

  private

  def initialize_client
    api_key = ENV["OPENAI_API_KEY"]

    unless api_key.present?
      Rails.logger.warn("OpenAI API key not configured. AI enrichment will use fallbacks.")
      return nil
    end

    OpenAI::Client.new(access_token: api_key)
  end

  def validate_event!
    raise AiEnrichmentError, "Event must be persisted" unless @event.persisted?
    raise AiEnrichmentError, "Event must have a description" if @event.description.blank?
  end

  def generate_tags
    return fallback_tags unless @client

    prompt = build_tags_prompt
    response = call_openai(prompt, max_tokens: 100)
    parse_tags_response(response)
  rescue StandardError => e
    Rails.logger.error("Tag generation failed: #{e.message}")
    fallback_tags
  end

  def generate_summary
    return fallback_summary unless @client

    prompt = build_summary_prompt
    response = call_openai(prompt, max_tokens: 150)
    parse_summary_response(response)
  rescue StandardError => e
    Rails.logger.error("Summary generation failed: #{e.message}")
    fallback_summary
  end

  def build_tags_prompt
    description = truncate_description(@event.description)

    <<~PROMPT
      Analyze this event and extract 3-5 relevant tags that describe it.
      Focus on: event type, atmosphere, audience, genre, and key themes.
      Return ONLY a comma-separated list of lowercase tags with hyphens (e.g., live-music, family-friendly).

      Event Title: #{@event.title}
      Event Category: #{@event.category || 'unknown'}
      Event Description: #{description}

      Tags:
    PROMPT
  end

  def build_summary_prompt
    description = truncate_description(@event.description)

    <<~PROMPT
      Create a concise, engaging 2-3 sentence summary of this event.
      Focus on what makes it unique and appealing. Write in present tense.
      Keep it under 200 characters.

      Event Title: #{@event.title}
      Event Category: #{@event.category || 'unknown'}
      Event Description: #{description}

      Summary:
    PROMPT
  end

  def call_openai(prompt, max_tokens: 150)
    response = @client.chat(
      parameters: {
        model: "gpt-4o-mini", # Using mini for cost efficiency
        messages: [
          { role: "system", content: "You are a helpful assistant that analyzes events and creates concise, accurate descriptions." },
          { role: "user", content: prompt }
        ],
        max_tokens: max_tokens,
        temperature: 0.7
      }
    )

    response.dig("choices", 0, "message", "content")&.strip
  end

  def parse_tags_response(response)
    return fallback_tags unless response.present?

    tags = response.split(",").map do |tag|
      tag.strip.downcase.gsub(/\s+/, "-")
    end.reject(&:blank?).uniq

    tags.first(5)
  end

  def parse_summary_response(response)
    return fallback_summary unless response.present?

    summary = response.strip
    summary += "." unless summary.match?(/[.!?]$/)

    summary
  end

  def truncate_description(description)
    return description if description.length <= MAX_DESCRIPTION_LENGTH

    "#{description[0...MAX_DESCRIPTION_LENGTH]}..."
  end

  def fallback_tags
    tags = []

    tags.concat(@event.tags) if @event.tags.present?

    tags << @event.category if @event.category.present?

    keywords = extract_keywords_from_title
    tags.concat(keywords)

    tags.uniq.first(5)
  end

  def extract_keywords_from_title
    stop_words = %w[the a an and or but in on at to for of with by]

    @event.title
      .downcase
      .split(/\W+/)
      .reject { |word| stop_words.include?(word) || word.length < 3 }
      .first(3)
  end

  def fallback_summary
    description = @event.description.to_s
    sentences = description.split(/[.!?]+/).first(2)
    summary = sentences.join(". ").strip

    if summary.length > 200
      summary = summary[0...197] + "..."
    end

    summary.presence || "Join us for #{@event.title}."
  end

  def default_result
    {
      tags: fallback_tags,
      summary: fallback_summary
    }
  end

  def handle_api_error(error)
    case error
    when OpenAI::Error
      # Use fallback for any OpenAI errors
      default_result
    else
      raise error
    end
  end

  def cache_key
    "ai_enrichment:#{@event.id}:#{@event.updated_at.to_i}"
  end

  def cached_result
    Rails.cache.read(cache_key)
  end

  def cache_result(result)
    Rails.cache.write(cache_key, result, expires_in: CACHE_DURATION)
  end
end
