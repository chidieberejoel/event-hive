# EventHive

A Rails-based event discovery platform that aggregates events from multiple sources with AI-powered recommendations and geospatial search.

## Features

- Multi-source event aggregation (Eventbrite, Meetup)
- Location-based search with PostGIS
- AI-powered event categorization and recommendations
- Interactive maps with Google Maps API
- Background job processing with Sidekiq

## Tech Stack

- Ruby on Rails 7.2+
- PostgreSQL with PostGIS
- Redis & Sidekiq
- Stimulus & Tailwind CSS
- OpenAI API

## Setup

1. Install dependencies:
   ```bash
   bundle install
   ```

2. Set up the database:
   ```bash
   rails db:create db:migrate db:seed
   ```

3. Configure environment variables in `.env` (Also include variables for Postgres and Redis):
   ```
   EVENTBRITE_API_KEY=your_key
   MEETUP_API_KEY=your_key
   OPENAI_API_KEY=your_key
   GOOGLE_MAPS_API_KEY=your_key
   ```


4. Start the server:
   ```bash
   rails server
   ```

## Background Jobs

Run Sidekiq for background event syncing:
```bash
bundle exec sidekiq
```
---
