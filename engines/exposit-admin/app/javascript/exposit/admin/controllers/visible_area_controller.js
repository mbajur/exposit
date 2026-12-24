import { Controller } from "@hotwired/stimulus"

const MIN_KEYBOARD_HEIGHT = 100

// iOS lays its on-screen keyboard over the page without resizing it. Tells the styles which part is still
// visible, so that what sits at the bottom of the screen stays above the keyboard (--visible-* in application.css).
export default class extends Controller {
  connect() {
    this.viewport = window.visualViewport
    this.update = this.update.bind(this)
    this.viewport?.addEventListener("resize", this.update)
    this.viewport?.addEventListener("scroll", this.update)
    if (this.viewport) this.update()
  }

  disconnect() {
    this.viewport?.removeEventListener("resize", this.update)
    this.viewport?.removeEventListener("scroll", this.update)
  }

  update() {
    const { height, offsetTop, scale } = this.viewport
    const root = document.documentElement
    // Zooming in makes the visible part smaller too.
    const keyboard = scale < 1.01 && root.clientHeight - height > MIN_KEYBOARD_HEIGHT
    const opened = keyboard && !root.style.getPropertyValue("--visible-height")

    if (keyboard) {
      root.style.setProperty("--visible-height", `${height}px`)
      root.style.setProperty("--visible-top", `${offsetTop}px`)
    } else {
      root.style.removeProperty("--visible-height")
      root.style.removeProperty("--visible-top")
    }

    const field = document.activeElement
    if (opened && field?.matches("input, select, textarea")) field.scrollIntoView({ block: "nearest" })
  }
}
