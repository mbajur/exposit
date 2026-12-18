import { Controller } from "@hotwired/stimulus"

// Shows the element full screen on demand (Esc or the button again leaves). Not remembered between page loads.
export default class extends Controller {
  static targets = [ "button" ]

  connect() {
    this.buttonTarget.hidden = !document.fullscreenEnabled
  }

  disconnect() {
    if (this.#active) document.exitFullscreen()
  }

  async toggle() {
    if (this.#active) {
      await document.exitFullscreen()
    } else {
      await this.element.requestFullscreen()
      this.element.querySelector(".cm-content, textarea:not([hidden])")?.focus()
    }
  }

  // fullscreenchange@document, so leaving with Esc updates the button too.
  sync() {
    const active = this.#active
    this.buttonTarget.textContent = active ? "Exit full screen" : "Full screen"
    this.buttonTarget.setAttribute("aria-pressed", active)
  }

  get #active() {
    return document.fullscreenElement === this.element
  }
}
