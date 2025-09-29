class EventsController < ApplicationController
  before_action :set_event, only: [:show]

  # GET /events
  # GET /events?lat=40.7128&lng=-74.0060&radius=10&category=music
  def index
    @search_service = EventSearchService.new(search_params)

    if @search_service.valid?
      @events = @search_service.search
      @total_count = @events.count
    else
      @events = Event.none
      @errors = @search_service.errors
      flash.now[:alert] = @errors.join(", ")
    end

    @page = (params[:page] || 1).to_i
    @per_page = (params[:limit] || 20).to_i

    respond_to do |format|
      format.html
      format.json { render json: EventSerializer.new(@events, serializer_params).serializable_hash }
    end
  end

  # GET /events/:id
  # GET /events/summer-music-festival-2025
  def show
    Rails.logger.info("Event viewed: #{@event.title} (ID: #{@event.id})")

    @nearby_events = find_nearby_events if @event.coordinates.present?
    @similar_events = find_similar_events

    respond_to do |format|
      format.html
      format.json { render json: EventSerializer.new(@event, serializer_params).serializable_hash }
    end
  end

  private

  def set_event
    @event = Event.published.find_by!(slug: params[:id]) || Event.published.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render file: "#{Rails.root}/public/404.html", status: :not_found, layout: false
  end

  def search_params
    params.permit(
      :lat, :lng, :radius,
      :category, :query, :q,
      :start_date, :end_date, :time_period,
      :sort_by, :page, :limit,
      tags: []
    )
  end

  def serializer_params
    {
      params: {
        include_venue: params[:include_venue].present?,
        include_distance: search_params[:lat].present? && search_params[:lng].present?
      }
    }
  end

  def find_nearby_events
    return [] unless @event.coordinates

    lng, lat = @event.coordinates.to_s.scan(/[-\d.]+/).map(&:to_f)

    Event.published
         .upcoming
         .where.not(id: @event.id)
         .within_radius(lat, lng, 10)
         .limit(5)
  end

  def find_similar_events
    Event.published
         .upcoming
         .where(category: @event.category)
         .where.not(id: @event.id)
         .limit(5)
  end
end
