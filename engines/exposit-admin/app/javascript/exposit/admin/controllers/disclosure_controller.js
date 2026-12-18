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
    document.addEventListener("click", this.outside)
    document.addEventListener("keydown", this.escape)
  }

  disconnect() {
    document.removeEventListener("click", this.outside)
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
