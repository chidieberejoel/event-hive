# frozen_string_literal: true

class EventSearchService
  DEFAULT_RADIUS_KM = 25
  MAX_RADIUS_KM = 100
  DEFAULT_LIMIT = 50
  MAX_LIMIT = 100

  attr_reader :params, :errors

  def initialize(params = {})
    safe_params = params.presence || {}
    @params = if safe_params.respond_to?(:with_indifferent_access)
      safe_params.with_indifferent_access
    else
      safe_params.to_h.with_indifferent_access rescue {}
    end

    @errors = []
    @base_query = Event.includes(:venue).published
  end

  def search
    validate_params
    return Event.none if errors.any?

    results = @base_query
    results = apply_geospatial_filter(results)
    results = apply_temporal_filter(results)
    results = apply_category_filter(results)
    results = apply_tags_filter(results)
    results = apply_text_search(results)
    results = apply_sorting(results)
    results = apply_pagination(results)

    results
  end

  def valid?
    validate_params
    errors.empty?
  end

  private

  def validate_params
    validate_geospatial_params
    validate_temporal_params
    validate_radius
    validate_limit
  end

  def validate_geospatial_params
    lat = @params[:lat]
    lng = @params[:lng]

    return unless lat.present? || lng.present?

    if lat.blank? || lng.blank?
      @errors << "Both latitude and longitude are required for geospatial search"
      return
    end

    lat_f = lat.to_f
    lng_f = lng.to_f

    unless lat_f.between?(-90, 90)
      @errors << "Latitude must be between -90 and 90"
    end

    unless lng_f.between?(-180, 180)
      @errors << "Longitude must be between -180 and 180"
    end
  end

  def validate_temporal_params
    start_date = @params[:start_date]
    end_date = @params[:end_date]

    return unless start_date.present? && end_date.present?

    begin
      start_d = Date.parse(start_date.to_s)
      end_d = Date.parse(end_date.to_s)

      if end_d < start_d
        @errors << "End date must be after start date"
      end
    rescue ArgumentError
      @errors << "Invalid date format"
    end
  end

  def validate_radius
    radius = @params[:radius]
    return unless radius.present?

    radius_i = radius.to_i
    if radius_i <= 0 || radius_i > MAX_RADIUS_KM
      @errors << "Radius must be between 1 and #{MAX_RADIUS_KM} km"
    end
  end

  def validate_limit
    limit = @params[:limit]
    return unless limit.present?

    limit_i = limit.to_i
    if limit_i <= 0 || limit_i > MAX_LIMIT
      @errors << "Limit must be between 1 and #{MAX_LIMIT}"
    end
  end

  def apply_geospatial_filter(query)
    return query unless geospatial_params_present?

    lat = @params[:lat].to_f
    lng = @params[:lng].to_f
    radius = (@params[:radius]&.to_i || DEFAULT_RADIUS_KM).clamp(1, MAX_RADIUS_KM)

    query.within_radius(lat, lng, radius)
  end

  def apply_temporal_filter(query)
    query = apply_time_period_filter(query)
    query = apply_date_range_filter(query)
    query
  end

  def apply_time_period_filter(query)
    case @params[:time_period]
    when "today"
      query.where(start_time: Time.current.beginning_of_day..Time.current.end_of_day)
    when "tomorrow"
      tomorrow = 1.day.from_now
      query.where(start_time: tomorrow.beginning_of_day..tomorrow.end_of_day)
    when "this_week"
      query.where(start_time: Time.current.beginning_of_week..Time.current.end_of_week)
    when "this_weekend"
      saturday = Time.current.next_occurring(:saturday).beginning_of_day
      sunday = saturday.end_of_day + 1.day
      query.where(start_time: saturday..sunday)
    when "next_week"
      next_week_start = 1.week.from_now.beginning_of_week
      next_week_end = next_week_start.end_of_week
      query.where(start_time: next_week_start..next_week_end)
    when "this_month"
      query.where(start_time: Time.current.beginning_of_month..Time.current.end_of_month)
    when "upcoming"
      query.upcoming
    when "past"
      query.past
    else
      query
    end
  end

  def apply_date_range_filter(query)
    start_date = @params[:start_date]
    end_date = @params[:end_date]

    return query unless start_date.present? || end_date.present?

    if start_date.present? && end_date.present?
      start_time = Date.parse(start_date.to_s).beginning_of_day
      end_time = Date.parse(end_date.to_s).end_of_day
      query.where(start_time: start_time..end_time)
    elsif start_date.present?
      start_time = Date.parse(start_date.to_s).beginning_of_day
      query.where("start_time >= ?", start_time)
    elsif end_date.present?
      end_time = Date.parse(end_date.to_s).end_of_day
      query.where("start_time <= ?", end_time)
    else
      query
    end
  rescue ArgumentError => e
    Rails.logger.error("Date parsing error: #{e.message}")
    query
  end

  def apply_category_filter(query)
    category = @params[:category]
    return query unless category.present?

    query.by_category(category)
  end

  def apply_tags_filter(query)
    tags = @params[:tags]
    return query unless tags.present?

    tags_array = tags.is_a?(Array) ? tags : [tags]
    query.by_tags(tags_array)
  end

  def apply_text_search(query)
    search_query = @params[:query] || @params[:q]
    return query unless search_query.present?

    query.search_text(search_query)
  end

  def apply_sorting(query)
    sort_by = @params[:sort_by] || "relevance"

    case sort_by
    when "date_asc", "date"
      query.order(start_time: :asc)
    when "date_desc"
      query.order(start_time: :desc)
    when "distance"
      if geospatial_params_present?
        lat = @params[:lat].to_f
        lng = @params[:lng].to_f
        query.nearest_to(lat, lng, MAX_LIMIT)
      else
        query.order(start_time: :asc)
      end
    when "popularity"
      query.order(interaction_count: :desc, start_time: :asc)
    when "relevance"
      # For text search, PostgreSQL handles relevance
      # For geospatial, sort by distance
      # Otherwise, sort by date
      if @params[:query].present?
        query.order(start_time: :asc)
      elsif geospatial_params_present?
        lat = @params[:lat].to_f
        lng = @params[:lng].to_f
        query.nearest_to(lat, lng, MAX_LIMIT)
      else
        query.order(start_time: :asc)
      end
    else
      query.order(start_time: :asc)
    end
  end

  def apply_pagination(query)
    page = (@params[:page]&.to_i || 1).clamp(1, Float::INFINITY)
    limit = (@params[:limit]&.to_i || DEFAULT_LIMIT).clamp(1, MAX_LIMIT)
    offset = (page - 1) * limit

    query.limit(limit).offset(offset)
  end

  def geospatial_params_present?
    @params[:lat].present? && @params[:lng].present?
  end
end
