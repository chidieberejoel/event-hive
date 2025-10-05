module EventsHelper
  def event_category_icon(category)
    icons = {
      "music" => "🎵",
      "food" => "🍽️",
      "sports" => "⚽",
      "arts" => "🎨",
      "business" => "💼",
      "technology" => "💻",
      "education" => "📚",
      "health" => "🏥",
      "community" => "👥"
    }

    icons[category&.downcase] || "📅"
  end

  def category_badge_class(category)
    classes = {
      "music" => "bg-red-500",
      "food" => "bg-orange-500",
      "sports" => "bg-teal-500",
      "arts" => "bg-purple-500",
      "business" => "bg-blue-500",
      "technology" => "bg-indigo-500",
      "education" => "bg-yellow-500",
      "health" => "bg-green-500",
      "community" => "bg-pink-500"
    }

    classes[category&.downcase] || "bg-gray-500"
  end

  def format_event_date_range(event)
    return "" unless event.start_time

    if event.end_time && event.end_time.to_date != event.start_time.to_date
      "#{event.start_time.strftime('%b %d, %Y')} - #{event.end_time.strftime('%b %d, %Y')}"
    elsif event.end_time
      "#{event.start_time.strftime('%b %d, %Y at %I:%M %p')} - #{event.end_time.strftime('%I:%M %p')}"
    else
      event.start_time.strftime("%b %d, %Y at %I:%M %p")
    end
  end

  def happening_soon?(event)
    return false unless event.start_time
    event.start_time > Time.current && event.start_time < 24.hours.from_now
  end

  def free_event?(event)
    event.price_range.blank? || event.price_range.downcase.include?("free")
  end

  def event_status_badge_class(status)
    case status&.downcase
    when "published"
      "bg-green-100 text-green-800"
    when "draft"
      "bg-gray-100 text-gray-800"
    when "cancelled"
      "bg-red-100 text-red-800"
    else
      "bg-gray-100 text-gray-800"
    end
  end

  def smart_truncate(text, length: 150)
    return "" if text.blank?

    truncate(strip_tags(text), length: length, separator: " ")
  end

  def format_distance(distance_km)
    return "" unless distance_km

    if distance_km < 1
      "#{(distance_km * 1000).round} m"
    else
      "#{distance_km.round(1)} km"
    end
  end

  def marker_color_for_category(category)
    {
      "music" => "#FF6B6B",
      "food" => "#FFA500",
      "sports" => "#4ECDC4",
      "arts" => "#9B59B6",
      "business" => "#3498DB",
      "technology" => "#6366F1"
    }[category&.downcase] || "#95A5A6"
  end

  def event_meta_tags(event)
    {
      title: event.title,
      description: smart_truncate(event.description || event.ai_summary, length: 160),
      keywords: event.ai_generated_tags&.join(", "),
      image: event.image.attached? ? url_for(event.image) : nil,
      type: "event",
      url: event_url(event)
    }
  end

  def can_edit_event?(event)
    # TODO; Add authentication check
    false
  end

  def format_price(price_range)
    return "Free" if price_range.blank?
    price_range
  end
end
