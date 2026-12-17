import { Controller } from "@hotwired/stimulus"

const POSITION_KEY = "template-editor-position"
const EXPANDED_KEY = "template-editor-expanded"
const MIN_VISIBLE = 80

export default class extends Controller {
  static targets = [ "frame", "panel", "toggle", "status", "expand" ]

  connect() {
    const saved = JSON.parse(localStorage.getItem(POSITION_KEY) || "null")
    if (saved) this.#moveTo(saved.left, saved.top)
    this.#setExpanded(localStorage.getItem(EXPANDED_KEY) === "true")
  }

  // Pointer capture keeps the drag going over the iframe, which would otherwise swallow the events.
  dragStart(event) {
    if (event.button !== 0 || this.#expanded || event.target.closest("button, input, a")) return

    const { left, top } = this.panelTarget.getBoundingClientRect()
    this.#drag = { x: event.clientX - left, y: event.clientY - top }
    event.currentTarget.setPointerCapture(event.pointerId)
    this.panelTarget.classList.add("template-preview__panel--dragging")
    event.preventDefault()
  }

  drag(event) {
    if (!this.#drag) return

    const container = this.element.getBoundingClientRect()
    this.#moveTo(event.clientX - container.left - this.#drag.x, event.clientY - container.top - this.#drag.y)
  }

  dragEnd() {
    if (!this.#drag) return

    this.#drag = null
    this.panelTarget.classList.remove("template-preview__panel--dragging")
    localStorage.setItem(POSITION_KEY, JSON.stringify({ left: this.panelTarget.offsetLeft, top: this.panelTarget.offsetTop }))
  }

  resetPosition(event) {
    if (this.#expanded || event?.target.closest("button, input, a")) return

    localStorage.removeItem(POSITION_KEY)
    this.panelTarget.style.left = this.panelTarget.style.top = ""
  }

  keepInView() {
    if (this.panelTarget.style.left) this.#moveTo(this.panelTarget.offsetLeft, this.panelTarget.offsetTop)
  }

  toggle() {
    const hidden = !this.panelTarget.hidden
    this.panelTarget.hidden = hidden
    this.toggleTarget.textContent = hidden ? "Show editor" : "Hide editor"
    this.toggleTarget.setAttribute("aria-expanded", !hidden)
  }

  // Expanded, the panel covers the whole preview and the code editor takes all the height left.
  toggleExpanded() {
    this.#setExpanded(!this.#expanded)
    localStorage.setItem(EXPANDED_KEY, this.#expanded)
  }

  saved(event) {
    if (!event.detail.success) {
      this.#status("Not saved")
      return
    }

    this.#status(`Saved at ${new Date().toLocaleTimeString()}`)
    this.frameTarget.contentWindow.location.reload()
  }

  saveShortcut(event) {
    if ((event.metaKey || event.ctrlKey) && event.key === "s") {
      event.preventDefault()
      this.element.querySelector("form").requestSubmit()
    }
  }

  // Keep the preview template when following links inside the website.
  frameLoaded() {
    const doc = this.frameTarget.contentDocument
    if (!doc) return

    const previewParam = new URL(this.frameTarget.src).searchParams.get("preview_template")
    doc.addEventListener("click", (event) => {
      const link = event.target.closest("a[href]")
      if (!link || event.defaultPrevented || event.metaKey || event.ctrlKey || event.shiftKey || link.target === "_blank") return

      const url = new URL(link.href, doc.baseURI)
      if (url.origin !== location.origin || url.pathname.startsWith("/admin")) return

      event.preventDefault()
      url.searchParams.set("preview_template", previewParam)
      this.frameTarget.contentWindow.location.assign(url)
    })
    doc.addEventListener("keydown", (event) => this.saveShortcut(event))
  }

  #drag = null

  get #expanded() {
    return this.panelTarget.classList.contains("template-preview__panel--expanded")
  }

  #setExpanded(expanded) {
    this.panelTarget.classList.toggle("template-preview__panel--expanded", expanded)
    if (this.hasExpandTarget) {
      this.expandTarget.textContent = expanded ? "Collapse" : "Expand"
      this.expandTarget.setAttribute("aria-pressed", expanded)
      this.expandTarget.title = expanded ? "Back to a floating window" : "Fill the whole preview area"
    }
  }

  // Keeps at least the handle reachable.
  #moveTo(left, top) {
    const { clientWidth: width, clientHeight: height } = this.element
    const panelWidth = this.panelTarget.offsetWidth
    this.panelTarget.style.left = `${Math.round(Math.min(Math.max(left, MIN_VISIBLE - panelWidth), width - MIN_VISIBLE))}px`
    this.panelTarget.style.top = `${Math.round(Math.min(Math.max(top, 0), height - MIN_VISIBLE / 2))}px`
  }

  #status(text) {
    if (this.hasStatusTarget) this.statusTarget.textContent = text
  }
}
