class EventsController < ApplicationController
  before_action :set_event, only: [:show]

  # GET /events
  def index
    @events = Event.published

    if params[:query].present?
      @events = @events.where(
        "title ILIKE ? OR description ILIKE ?",
        "%#{params[:query]}%",
        "%#{params[:query]}%"
      )
    end

    if params[:category].present?
      @events = @events.where(category: params[:category])
    end

    if params[:time_period].present?
      @events = apply_time_filter(@events, params[:time_period])
    end

    if params[:lat].present? && params[:lng].present?
      lat = params[:lat].to_f
      lng = params[:lng].to_f
      radius = params[:radius]&.to_i || 25

      @events = @events.within_radius(lat, lng, radius)
    end

    @events = apply_sorting(@events, params[:sort_by])

    @total_count = @events.count
    @events = @events.page(params[:page]).per(24)

    respond_to do |format|
      format.html
      format.json { render json: @events }
    end
  end

  # GET /events/:slug
  def show
    @similar_events = Event.published
                           .where(category: @event.category)
                           .where.not(id: @event.id)
                           .limit(4)

    if @event.coordinates.present?
      @nearby_events = Event.published
                            .nearest_to(@event.coordinates.y, @event.coordinates.x, 10)
                            .where.not(id: @event.id)
                            .limit(5)
    else
      @nearby_events = []
    end

    respond_to do |format|
      format.html
      format.json { render json: @event }
    end
  end

  private

  def set_event
    @event = Event.published.find_by(slug: params[:id]) ||
             Event.published.find_by(id: params[:id])

    unless @event
      redirect_to events_path, alert: "Event not found"
    end
  end

  def apply_time_filter(scope, period)
    case period
    when "today"
      scope.where("start_time >= ? AND start_time < ?",
                  Time.current.beginning_of_day,
                  Time.current.end_of_day)
    when "tomorrow"
      scope.where("start_time >= ? AND start_time < ?",
                  1.day.from_now.beginning_of_day,
                  1.day.from_now.end_of_day)
    when "this_week"
      scope.where("start_time >= ? AND start_time < ?",
                  Time.current.beginning_of_week,
                  Time.current.end_of_week)
    when "this_weekend"
      scope.where("start_time >= ? AND start_time < ?",
                  Time.current.end_of_week.beginning_of_day - 2.days,
                  Time.current.end_of_week)
    when "next_week"
      scope.where("start_time >= ? AND start_time < ?",
                  1.week.from_now.beginning_of_week,
                  1.week.from_now.end_of_week)
    when "this_month"
      scope.where("start_time >= ? AND start_time < ?",
                  Time.current.beginning_of_month,
                  Time.current.end_of_month)
    else
      scope
    end
  end

  def apply_sorting(scope, sort_by)
    case sort_by
    when "date"
      scope.order(start_time: :asc)
    when "distance"
      scope
    when "popularity"
      scope.order(created_at: :desc)
    else
      scope.order(start_time: :asc)
    end
  end
end
