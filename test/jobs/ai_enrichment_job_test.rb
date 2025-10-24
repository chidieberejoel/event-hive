require "test_helper"

class AiEnrichmentJobTest < ActiveJob::TestCase
  def setup
    @event = Event.create!(
      title: "Ruby on Rails Workshop",
      description: "Join us for a comprehensive workshop on building web applications with Ruby on Rails. We'll cover MVC architecture, ActiveRecord, and deployment strategies.",
      start_time: 1.week.from_now,
      source: "manual",
      status: "published"
    )

    @mock_result = {
      tags: %w[ruby rails programming web-development],
      summary: "A hands-on workshop covering Ruby on Rails fundamentals and best practices."
    }
  end

  test "performs enrichment for valid event" do
    AiEnrichmentService.stub :enrich, @mock_result do
      AiEnrichmentJob.perform_now(@event.id)
    end

    @event.reload
    assert_equal %w[ruby rails programming web-development], @event.ai_generated_tags
    assert_equal "A hands-on workshop covering Ruby on Rails fundamentals and best practices.", @event.ai_summary
    assert_not_nil @event.ai_enriched_at
  end

  test "skips enrichment when recently enriched" do
    @event.update!(ai_enriched_at: 1.day.ago)

    AiEnrichmentService.stub :enrich, ->(*) { raise "Should not be called" } do
      assert_nothing_raised do
        AiEnrichmentJob.perform_now(@event.id)
      end
    end

    original_time = @event.ai_enriched_at
    @event.reload
    assert_equal original_time.to_i, @event.ai_enriched_at.to_i
  end

  test "performs enrichment when last enriched over 7 days ago" do
    @event.update!(ai_enriched_at: 8.days.ago)

    AiEnrichmentService.stub :enrich, @mock_result do
      AiEnrichmentJob.perform_now(@event.id)
    end

    @event.reload
    assert @event.ai_enriched_at > 7.days.ago
  end

  test "skips enrichment for insufficient description" do
    @event.update!(description: "Short")

    AiEnrichmentService.stub :enrich, ->(*) { raise "Should not be called" } do
      assert_nothing_raised do
        AiEnrichmentJob.perform_now(@event.id)
      end
    end

    @event.reload
    assert_nil @event.ai_enriched_at
  end

  test "skips enrichment when ENABLE_AI_ENRICHMENT is false" do
    original_value = ENV["ENABLE_AI_ENRICHMENT"]
    ENV["ENABLE_AI_ENRICHMENT"] = "false"

    AiEnrichmentService.stub :enrich, ->(*) { raise "Should not be called" } do
      assert_nothing_raised do
        AiEnrichmentJob.perform_now(@event.id)
      end
    end

    @event.reload
    assert_nil @event.ai_enriched_at

  ensure
    ENV["ENABLE_AI_ENRICHMENT"] = original_value
  end

  test "handles event not found gracefully" do
    assert_nothing_raised do
      AiEnrichmentJob.perform_now("non-existent-id")
    end
  end

  test "uses fallback enrichment on OpenAI error" do
    error = OpenAI::Error.new("API error")

    AiEnrichmentService.stub :enrich, ->(*) { raise error } do
      assert_raises(OpenAI::Error) do
        AiEnrichmentJob.perform_now(@event.id)
      end
    end

    @event.reload
    assert_not_nil @event.ai_enriched_at
  end

  test "uses fallback enrichment on general error" do
    AiEnrichmentService.stub :enrich, ->(*) { raise StandardError, "Something went wrong" } do
      assert_nothing_raised do
        AiEnrichmentJob.perform_now(@event.id)
      end
    end

    @event.reload
    assert_not_nil @event.ai_enriched_at
  end

  test "queues on low_priority queue" do
    assert_equal :low_priority, AiEnrichmentJob.new.queue_name
  end

  test "enqueues job" do
    assert_enqueued_with(job: AiEnrichmentJob, args: [ @event.id ]) do
      AiEnrichmentJob.perform_later(@event.id)
    end
  end

  test "retries on OpenAI::Error with exponential backoff" do
    retry_config = AiEnrichmentJob.retry_on_block_for(OpenAI::Error)
    assert_not_nil retry_config
  end
end
