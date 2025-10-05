import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["form", "results", "categoryFilter", "dateFilter", "locationInput"]
  static values = {
    debounceDelay: { type: Number, default: 300 }
  }

  connect() {
    this.timeout = null
    this.setupGeolocation()
  }

  disconnect() {
    if (this.timeout) {
      clearTimeout(this.timeout)
    }
  }

  search() {
    clearTimeout(this.timeout)

    this.timeout = setTimeout(() => {
      this.submitForm()
    }, this.debounceDelayValue)
  }

  submitForm() {
    this.formTarget.requestSubmit()
  }

  filterByCategory(event) {
    const category = event.target.value
    this.updateHiddenInput('category', category)
    this.submitForm()
  }

  filterByDate(event) {
    const period = event.target.value
    this.updateHiddenInput('time_period', period)
    this.submitForm()
  }

  clearFilters(event) {
    event.preventDefault()

    this.formTarget.reset()

    const url = new URL(window.location)
    url.search = ''
    window.history.pushState({}, '', url)

    this.submitForm()
  }

  useCurrentLocation(event) {
    event.preventDefault()

    if (!navigator.geolocation) {
      alert('Geolocation is not supported by your browser')
      return
    }

    const button = event.currentTarget
    const originalText = button.textContent

    button.textContent = 'Getting location...'
    button.disabled = true

    navigator.geolocation.getCurrentPosition(
      position => {
        const { latitude, longitude } = position.coords
        
        this.updateHiddenInput('lat', latitude)
        this.updateHiddenInput('lng', longitude)
        this.updateLocationDisplay(latitude, longitude)
        
        button.textContent = 'Location found!'
        
        setTimeout(() => {
          button.textContent = originalText
          button.disabled = false
        }, 2000)

        this.submitForm()
      },
      error => {
        console.error('Geolocation error:', error)
        alert('Unable to get your location. Please enter it manually.')
        
        button.textContent = originalText
        button.disabled = false
      },
      {
        enableHighAccuracy: true,
        timeout: 5000,
        maximumAge: 0
      }
    )
  }

  updateHiddenInput(name, value) {
    let input = this.formTarget.querySelector(`input[name="${name}"]`)
    
    if (!input) {
      input = document.createElement('input')
      input.type = 'hidden'
      input.name = name
      this.formTarget.appendChild(input)
    }
    
    input.value = value
  }

  updateLocationDisplay(lat, lng) {
    const displayElement = document.querySelector('[data-location-display]')
    if (displayElement) {
      displayElement.textContent = `${lat.toFixed(4)}, ${lng.toFixed(4)}`
    }
  }

  setupGeolocation() {
    const urlParams = new URLSearchParams(window.location.search)
    
    if (!urlParams.has('lat') && !urlParams.has('lng')) {
      // Could auto-request location here if desired
      // this.requestGeolocation()
    }
  }

  updateRadius(event) {
    const radius = event.target.value
    const display = document.querySelector('[data-radius-display]')
    
    if (display) {
      display.textContent = `${radius} km`
    }

    this.search()
  }

  updateSort(event) {
    const sortBy = event.target.value
    this.updateHiddenInput('sort_by', sortBy)
    this.submitForm()
  }

  toggleAdvancedFilters(event) {
    event.preventDefault()
    
    const advancedFilters = document.querySelector('[data-advanced-filters]')
    if (advancedFilters) {
      advancedFilters.classList.toggle('hidden')
    }
  }

  toggleTag(event) {
    const tag = event.currentTarget.dataset.tag
    const tagsInput = this.formTarget.querySelector('input[name="tags[]"]')
    
    if (!tagsInput) {
      const input = document.createElement('input')
      input.type = 'hidden'
      input.name = 'tags[]'
      input.value = tag
      this.formTarget.appendChild(input)
    }

    event.currentTarget.classList.toggle('active')
    this.search()
  }
}
