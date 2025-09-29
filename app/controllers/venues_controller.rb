class VenuesController < ApplicationController
  before_action :set_venue, only: [:show]

  # GET /venues
  def index
    @venues = Venue.all

    @venues = @venues.by_city(params[:city]) if params[:city].present?
    @venues = @venues.by_venue_type(params[:venue_type]) if params[:venue_type].present?

    if params[:lat].present? && params[:lng].present?
      lat = params[:lat].to_f
      lng = params[:lng].to_f
      radius = (params[:radius] || 25).to_i.clamp(1, 100)

      @venues = @venues.within_radius(lat, lng, radius)
    end

    page = (params[:page] || 1).to_i
    per_page = (params[:limit] || 20).to_i.clamp(1, 100)
    @venues = @venues.limit(per_page).offset((page - 1) * per_page)

    @total_count = @venues.count

    respond_to do |format|
      format.html
      format.json { render json: VenueSerializer.new(@venues).serializable_hash }
    end
  end

  # GET /venues/:id
  def show
    @upcoming_events = @venue.events.published.upcoming.order(start_time: :asc).limit(10)
    @past_events_count = @venue.events.past.count

    respond_to do |format|
      format.html
      format.json { render json: VenueSerializer.new(@venue, params: { include_events: true }).serializable_hash }
    end
  end

  private

  def set_venue
    @venue = Venue.find_by!(slug: params[:id]) || Venue.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render file: "#{Rails.root}/public/404.html", status: :not_found, layout: false
  end
end
