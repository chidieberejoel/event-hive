module Api
  module V1
    class VenuesController < Api::V1::BaseController
      before_action :set_venue, only: [ :show ]

      # GET /api/v1/venues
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

        total_count = @venues.count
        page = (params[:page] || 1).to_i
        limit = (params[:limit] || 20).to_i.clamp(1, 100)
        @venues = @venues.limit(limit).offset((page - 1) * limit)

        render json: VenueSerializer.new(
          @venues,
          params: serializer_params,
          meta: { page: page, per_page: limit, count: total_count }
        ).serializable_hash, status: :ok
      end

      # GET /api/v1/venues/:id
      def show
        render json: VenueSerializer.new(
          @venue,
          params: serializer_params
        ).serializable_hash, status: :ok
      end

      private

      def set_venue
        @venue = Venue.find_by(slug: params[:id]) || Venue.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: {
          errors: [ { title: "Not Found", detail: "Venue not found" } ]
        }, status: :not_found
      end

      def serializer_params
        {
          include_events: params[:include].to_s.split(",").include?("events"),
          include_distance: params[:lat].present? && params[:lng].present?
        }
      end
    end
  end
end
