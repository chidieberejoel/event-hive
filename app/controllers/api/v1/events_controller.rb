module Api
  module V1
    class EventsController < Api::V1::BaseController
      before_action :set_event, only: [ :show ]

      # GET /api/v1/events
      def index
        @search_service = EventSearchService.new(search_params)

        if @search_service.valid?
          @events = @search_service.search

          render json: EventSerializer.new(
            @events,
            params: serializer_params,
            meta: pagination_meta(@events)
          ).serializable_hash, status: :ok
        else
          render json: {
            errors: format_errors(@search_service.errors)
          }, status: :unprocessable_entity
        end
      end

      # GET /api/v1/events/:id
      def show
        render json: EventSerializer.new(
          @event,
          params: serializer_params
        ).serializable_hash, status: :ok
      end

      # GET /api/v1/events/trending
      def trending
        timeframe = params[:timeframe] || "week"
        limit = [params[:limit]&.to_i || 20, 50].min

        cutoff_date = case timeframe
                      when "day" then 1.day.ago
                      when "week" then 1.week.ago
                      when "month" then 1.month.ago
                      else 1.week.ago
                      end

        @events = Event.published
                       .upcoming
                       .left_joins(:event_interactions)
                       .where("event_interactions.created_at > ? OR event_interactions.created_at IS NULL", cutoff_date)
                       .group("events.id")
                       .select("events.*, COUNT(event_interactions.id) as interaction_count")
                       .order("interaction_count DESC, events.start_time ASC")
                       .limit(limit)

        render json: EventSerializer.new(
          @events,
          params: serializer_params,
          meta: {
            count: @events.count,
            timeframe: timeframe,
            updated_at: Time.current.iso8601
          }
        ).serializable_hash, status: :ok
      end

      # GET /api/v1/events/nearby
      def nearby
        lat = params[:lat]&.to_f
        lng = params[:lng]&.to_f
        radius = (params[:radius] || 25).to_i.clamp(1, 100)
        limit = (params[:limit] || 20).to_i.clamp(1, 100)

        unless lat && lng
          return render json: {
            errors: [ { title: "Invalid parameters", detail: "lat and lng are required" } ]
          }, status: :unprocessable_entity
        end

        @events = Event.published
                       .upcoming
                       .within_radius(lat, lng, radius)
                       .nearest_to(lat, lng, limit)

        render json: EventSerializer.new(
          @events,
          params: serializer_params.merge(include_distance: true),
          meta: { count: @events.count }
        ).serializable_hash, status: :ok
      end

      private

      def set_event
        @event = Event.published.find_by(slug: params[:id]) || Event.published.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: {
          errors: [ { title: "Not Found", detail: "Event not found" } ]
        }, status: :not_found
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
          include_venue: params[:include].to_s.split(",").include?("venue"),
          include_distance: search_params[:lat].present? && search_params[:lng].present?
        }
      end

      def pagination_meta(collection)
        page = (params[:page] || 1).to_i
        limit = (params[:limit] || 20).to_i.clamp(1, 100)

        {
          page: page,
          per_page: limit,
          count: collection.count
        }
      end

      def format_errors(errors)
        errors.map do |error|
          {
            title: "Validation Error",
            detail: error
          }
        end
      end
    end
  end
end
