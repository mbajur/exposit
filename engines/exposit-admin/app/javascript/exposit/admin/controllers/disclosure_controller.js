import { Controller } from "@hotwired/stimulus"

// A <details> menu that closes on Escape, on a click outside it, and when a choice is made.
export default class extends Controller {
  connect() {
    this.outside = ({ target }) => { if (!this.element.contains(target)) this.close() }
    this.escape = (event) => {
      if (event.key === "Escape" && this.element.open) {
        this.close()
        this.element.querySelector("summary").focus()
      }
    }
    // iOS sends no clicks from places that don't react to them.
    this.touchOutside = (event) => { if (event.pointerType === "touch") this.outside(event) }
    document.addEventListener("click", this.outside)
    document.addEventListener("pointerdown", this.touchOutside)
    document.addEventListener("keydown", this.escape)
  }

  disconnect() {
    document.removeEventListener("click", this.outside)
    document.removeEventListener("pointerdown", this.touchOutside)
    document.removeEventListener("keydown", this.escape)
  }

  close() {
    this.element.open = false
  }

  // Lets keyboard users pick an item that isn't natively focusable-and-clickable, like a <label>.
  activate(event) {
    event.preventDefault()
    event.currentTarget.click()
  }
}
