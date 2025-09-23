Rails.application.config.after_initialize do
  if Rails.env.production?
    Rails.application.routes.default_url_options[:host] = ENV.fetch("APP_HOST", "eventhive.com")
    Rails.application.routes.default_url_options[:protocol] = "https"
  else
    Rails.application.routes.default_url_options[:host] = "localhost:3000"
    Rails.application.routes.default_url_options[:protocol] = "http"
  end

  Rails.application.config.active_storage.variant_processor = :vips

  Rails.application.config.active_storage.previewers = [
    ActiveStorage::Previewer::PopplerPDFPreviewer,
    ActiveStorage::Previewer::MuPDFPreviewer,
    ActiveStorage::Previewer::VideoPreviewer
  ]

  Rails.application.config.active_storage.content_types_to_serve_as_binary = %w[
    text/html
    text/javascript
    image/svg+xml
    application/postscript
    application/x-shockwave-flash
    text/xml
    application/xml
    application/xhtml+xml
    application/mathml+xml
    text/cache-manifest
  ]

  Rails.logger.info("✅ Active Storage configured for #{Rails.env}")
end

# Configure image variants for different sizes
# Usage: event.image.variant(:thumb)
Rails.application.config.active_storage.variants = {
  thumb: { resize_to_limit: [ 150, 150 ] },
  medium: { resize_to_limit: [ 500, 500 ] },
  large: { resize_to_limit: [ 1000, 1000 ] }
}
