import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["container"]
  static values = {
    events: Array,
    centerLat: { type: Number, default: 40.7128 },
    centerLng: { type: Number, default: -74.0060 },
    zoom: { type: Number, default: 12 },
    apiKey: String
  }

  connect() {
    this.initializeMap()
  }

  disconnect() {
    this.cleanup()
  }

  initializeMap() {
    if (typeof google === 'undefined') {
      this.loadGoogleMapsScript()
      return
    }

    this.map = new google.maps.Map(this.containerTarget, {
      center: { lat: this.centerLatValue, lng: this.centerLngValue },
      zoom: this.zoomValue,
      mapTypeControl: false,
      fullscreenControl: true,
      streetViewControl: false,
      styles: this.getMapStyles()
    })

    this.infoWindow = new google.maps.InfoWindow()
    this.markers = []
    this.addMarkers()
  }

  loadGoogleMapsScript() {
    if (document.querySelector('script[src*="maps.googleapis.com"]')) {
      return
    }

    const script = document.createElement('script')
    script.src = `https://maps.googleapis.com/maps/api/js?key=${this.apiKeyValue}&libraries=places`
    script.async = true
    script.defer = true
    script.onload = () => this.initializeMap()
    document.head.appendChild(script)
  }

  addMarkers() {
    this.clearMarkers()

    if (!this.eventsValue || this.eventsValue.length === 0) {
      return
    }

    this.eventsValue.forEach(event => {
      if (!event.coordinates) return

      const marker = new google.maps.Marker({
        position: { lat: event.coordinates.lat, lng: event.coordinates.lng },
        map: this.map,
        title: event.title,
        animation: google.maps.Animation.DROP,
        icon: this.getMarkerIcon(event.category)
      })

      marker.addListener('click', () => {
        this.showInfoWindow(marker, event)
      })

      this.markers.push(marker)
    })

    this.fitBounds()
  }

  showInfoWindow(marker, event) {
    const content = this.buildInfoWindowContent(event)
    this.infoWindow.setContent(content)
    this.infoWindow.open(this.map, marker)
  }

  buildInfoWindowContent(event) {
    return `
      <div class="event-info-window">
        ${event.image_url ? `<img src="${event.image_url}" alt="${event.title}" class="event-info-image">` : ''}
        <div class="event-info-content">
          <h3 class="event-info-title">${this.escapeHtml(event.title)}</h3>
          <p class="event-info-date">${event.formatted_date}</p>
          ${event.location_name ? `<p class="event-info-location">${this.escapeHtml(event.location_name)}</p>` : ''}
          ${event.price_range ? `<p class="event-info-price">${this.escapeHtml(event.price_range)}</p>` : '<p class="event-info-price">Free</p>'}
          <a href="/events/${event.slug}" class="event-info-link">View Details →</a>
        </div>
      </div>
    `
  }

  getMarkerIcon(category) {
    const colors = {
      music: '#FF6B6B',
      food: '#FFA500',
      sports: '#4ECDC4',
      arts: '#9B59B6',
      business: '#3498DB',
      default: '#95A5A6'
    }

    const color = colors[category] || colors.default

    return {
      path: google.maps.SymbolPath.CIRCLE,
      fillColor: color,
      fillOpacity: 0.9,
      strokeWeight: 2,
      strokeColor: '#FFFFFF',
      scale: 8
    }
  }

  fitBounds() {
    if (this.markers.length === 0) return

    const bounds = new google.maps.LatLngBounds()
    this.markers.forEach(marker => {
      bounds.extend(marker.getPosition())
    })

    this.map.fitBounds(bounds)

    if (this.markers.length === 1) {
      this.map.setZoom(14)
    }
  }

  clearMarkers() {
    this.markers.forEach(marker => marker.setMap(null))
    this.markers = []
  }

  eventsValueChanged() {
    if (this.map) {
      this.addMarkers()
    }
  }

  recenter(lat, lng, zoom = 12) {
    if (!this.map) return

    this.map.setCenter({ lat, lng })
    this.map.setZoom(zoom)
  }

  getMapStyles() {
    return [
      {
        featureType: 'poi.business',
        stylers: [{ visibility: 'off' }]
      },
      {
        featureType: 'transit',
        elementType: 'labels.icon',
        stylers: [{ visibility: 'off' }]
      }
    ]
  }

  escapeHtml(text) {
    const map = {
      '&': '&amp;',
      '<': '&lt;',
      '>': '&gt;',
      '"': '&quot;',
      "'": '&#039;'
    }
    return text.replace(/[&<>"']/g, m => map[m])
  }

  cleanup() {
    if (this.infoWindow) {
      this.infoWindow.close()
    }
    this.clearMarkers()
  }
}
