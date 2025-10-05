import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["favorite", "share"]
  static values = {
    eventId: Number,
    favorited: Boolean
  }

  connect() {
    this.setupAnimations()
  }

  toggleFavorite(event) {
    event.preventDefault()

    if (!this.isAuthenticated()) {
      window.location.href = '/login'
      return
    }

    const icon = this.favoriteTarget.querySelector('i') || this.favoriteTarget.querySelector('svg')

    this.favoritedValue = !this.favoritedValue
    this.updateFavoriteIcon(icon)

    this.saveFavoriteStatus()
  }

  async saveFavoriteStatus() {
    try {
      const response = await fetch(`/api/v1/events/${this.eventIdValue}/favorite`, {
        method: this.favoritedValue ? 'POST' : 'DELETE',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': this.getCSRFToken()
        }
      })

      if (!response.ok) {
        this.favoritedValue = !this.favoritedValue
        this.updateFavoriteIcon(this.favoriteTarget.querySelector('i'))
        throw new Error('Failed to save favorite status')
      }
    } catch (error) {
      console.error('Error saving favorite:', error)
      this.showNotification('Failed to update favorite', 'error')
    }
  }

  updateFavoriteIcon(icon) {
    if (!icon) return

    if (this.favoritedValue) {
      icon.classList.remove('far')
      icon.classList.add('fas')
      icon.style.color = '#FF6B6B'
    } else {
      icon.classList.remove('fas')
      icon.classList.add('far')
      icon.style.color = ''
    }
  }

  async share(event) {
    event.preventDefault()

    const shareData = {
      title: this.element.dataset.eventTitle,
      text: this.element.dataset.eventDescription,
      url: window.location.origin + `/events/${this.element.dataset.eventSlug}`
    }

    if (navigator.share) {
      try {
        await navigator.share(shareData)
      } catch (error) {
        if (error.name !== 'AbortError') {
          console.error('Error sharing:', error)
        }
      }
    } else {
      this.copyToClipboard(shareData.url)
    }
  }

  async copyToClipboard(text) {
    try {
      await navigator.clipboard.writeText(text)
      this.showNotification('Link copied to clipboard!', 'success')
    } catch (error) {
      console.error('Failed to copy:', error)
      this.showNotification('Failed to copy link', 'error')
    }
  }

  setupAnimations() {
    this.element.addEventListener('mouseenter', () => {
      this.element.style.transform = 'translateY(-4px)'
      this.element.style.boxShadow = '0 8px 16px rgba(0, 0, 0, 0.1)'
    })

    this.element.addEventListener('mouseleave', () => {
      this.element.style.transform = 'translateY(0)'
      this.element.style.boxShadow = ''
    })
  }

  isAuthenticated() {
    return document.querySelector('meta[name="user-authenticated"]')?.content === 'true'
  }

  getCSRFToken() {
    return document.querySelector('meta[name="csrf-token"]')?.content || ''
  }

  showNotification(message, type = 'info') {
    const notification = document.createElement('div')
    notification.className = `notification notification-${type}`
    notification.textContent = message
    notification.style.cssText = `
      position: fixed;
      top: 20px;
      right: 20px;
      padding: 12px 20px;
      background: ${type === 'success' ? '#10B981' : type === 'error' ? '#EF4444' : '#3B82F6'};
      color: white;
      border-radius: 8px;
      box-shadow: 0 4px 6px rgba(0, 0, 0, 0.1);
      z-index: 1000;
      animation: slideIn 0.3s ease-out;
    `

    document.body.appendChild(notification)

    setTimeout(() => {
      notification.style.animation = 'slideOut 0.3s ease-out'
      setTimeout(() => notification.remove(), 300)
    }, 3000)
  }

  toggleDescription(event) {
    event.preventDefault()
    
    const description = this.element.querySelector('[data-description]')
    const button = event.currentTarget

    if (description.classList.contains('line-clamp-3')) {
      description.classList.remove('line-clamp-3')
      button.textContent = 'Show less'
    } else {
      description.classList.add('line-clamp-3')
      button.textContent = 'Show more'
    }
  }
}
