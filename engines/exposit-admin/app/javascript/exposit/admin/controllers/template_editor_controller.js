import { Controller } from "@hotwired/stimulus"

const WIDTH_KEY = "template-editor-width"
const DEFAULT_WIDTH = 50
const MIN_WIDTH = 20
const MAX_WIDTH = 80
const KEY_STEP = 2

// The template editor page: a resizable split between the Liquid editor and the website preview,
// the settings and help dialogs, and saving (button or ⌘S / Ctrl+S), which reloads the preview.
export default class extends Controller {
  static targets = [ "frame", "divider", "settings", "status", "view" ]
  static values = { websiteHost: String }

  connect() {
    this.#setWidth(Number(localStorage.getItem(WIDTH_KEY)) || DEFAULT_WIDTH)
  }

  // Resizing. Pointer capture keeps the drag going over the iframe, which would otherwise swallow it.
  resizeStart(event) {
    if (event.button !== 0) return

    event.currentTarget.setPointerCapture(event.pointerId)
    this.element.classList.add("template-editor--resizing")
    this.#resizing = true
    event.preventDefault()
  }

  resize(event) {
    if (!this.#resizing) return

    // So the divider's middle follows the pointer.
    const { left, width } = this.element.getBoundingClientRect()
    this.#setWidth((event.clientX - left - this.dividerTarget.offsetWidth / 2) / width * 100)
  }

  resizeEnd() {
    if (!this.#resizing) return

    this.#resizing = false
    this.element.classList.remove("template-editor--resizing")
    this.#saveWidth()
  }

  resizeWithKeys(event) {
    const step = { ArrowLeft: -KEY_STEP, ArrowRight: KEY_STEP }[event.key]
    if (step) {
      event.preventDefault()
      this.#setWidth(this.#width + step)
      this.#saveWidth()
    } else if (event.key === "Home" || event.key === "End") {
      event.preventDefault()
      this.#setWidth(event.key === "Home" ? MIN_WIDTH : MAX_WIDTH)
      this.#saveWidth()
    }
  }

  resetWidth() {
    localStorage.removeItem(WIDTH_KEY)
    this.#setWidth(DEFAULT_WIDTH)
  }

  // Phones only have room for the code or the preview.
  showView({ currentTarget, params }) {
    this.element.dataset.view = params.view
    this.viewTargets.forEach((button) => button.setAttribute("aria-pressed", button === currentTarget))
  }

  // Dialogs (settings, help). The opening button names its dialog's id.
  openDialog({ params }) {
    document.getElementById(params.dialog).showModal()
  }

  closeDialog(event) {
    event.currentTarget.closest("dialog").close()
  }

  // A click on the dialog element itself (not its contents) is a click on the backdrop.
  closeDialogOnBackdrop(event) {
    if (event.target === event.currentTarget) event.currentTarget.close()
  }

  // Saving
  saved(event) {
    if (event.target.id !== "template_form") return

    if (event.detail.success) {
      this.#status(`Saved at ${new Date().toLocaleTimeString()}`)
      this.settingsTarget.close()
      this.frameTarget.contentWindow.location.reload()
    } else {
      this.#status("Not saved")
    }
  }

  saveShortcut(event) {
    if ((event.metaKey || event.ctrlKey) && event.key === "s") {
      event.preventDefault()
      this.element.querySelector("#template_form").requestSubmit()
    }
  }

  // Keeps the preview template when following links inside the website, and ⌘S working there too.
  frameLoaded() {
    const doc = this.frameTarget.contentDocument
    if (!doc) return

    const previewParam = new URL(this.frameTarget.src).searchParams.get("preview_template")
    doc.addEventListener("click", (event) => {
      const link = event.target.closest("a[href]")
      if (!link || event.defaultPrevented || event.metaKey || event.ctrlKey || event.shiftKey || link.target === "_blank") return

      const url = new URL(link.href, doc.baseURI)
      // The admin can be open on the site's other host (with or without www), the only one signed in to.
      if (url.hostname === this.websiteHostValue) url.hostname = location.hostname
      if (url.origin !== location.origin || url.pathname.startsWith("/admin")) return

      event.preventDefault()
      url.searchParams.set("preview_template", previewParam)
      this.frameTarget.contentWindow.location.assign(url)
    })
    doc.addEventListener("keydown", (event) => this.saveShortcut(event))
  }

  #resizing = false
  #width = DEFAULT_WIDTH

  #setWidth(percent) {
    this.#width = Math.round(Math.min(Math.max(percent, MIN_WIDTH), MAX_WIDTH) * 10) / 10
    this.element.style.setProperty("--template-editor-width", `${this.#width}%`)
    this.dividerTarget.setAttribute("aria-valuenow", Math.round(this.#width))
    this.dividerTarget.setAttribute("aria-valuemin", MIN_WIDTH)
    this.dividerTarget.setAttribute("aria-valuemax", MAX_WIDTH)
  }

  #saveWidth() {
    localStorage.setItem(WIDTH_KEY, this.#width)
  }

  #status(text) {
    this.statusTarget.textContent = text
  }
}
