import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "menu", "frame" ]

  open(event) {
    const row = event.target.closest("[data-contextmenu-url]")
    if (!row || !this.element.contains(row)) return

    event.preventDefault()
    this.#cursor = { x: event.clientX, y: event.clientY }
    this.frameTarget.innerHTML = `<p class="contextmenu__loading">…</p>`
    this.frameTarget.removeAttribute("src") // so the same menu reloads too
    this.frameTarget.src = row.dataset.contextmenuUrl

    this.menuTarget.hidden = false
    this.#position()
  }

  loaded() {
    if (this.menuTarget.hidden) return

    this.#position()
    this.frameTarget.querySelector("a, button")?.focus({ preventScroll: true })
  }

  close() {
    this.menuTarget.hidden = true
  }

  closeOnClick(event) {
    if (event.button === 0) this.close()
  }

  closeOnEscape(event) {
    if (event.key === "Escape" && !this.menuTarget.hidden) this.close()
  }

  #cursor = { x: 0, y: 0 }

  #position() {
    const { x, y } = this.#cursor
    const { offsetWidth: width, offsetHeight: height } = this.menuTarget
    this.menuTarget.style.left = `${Math.max(0, Math.min(x, window.innerWidth - width))}px`
    this.menuTarget.style.top = `${Math.max(0, Math.min(y, window.innerHeight - height))}px`
  }
}
