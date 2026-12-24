import { Controller } from "@hotwired/stimulus"

// One menu for all rows, loaded from the row's data-contextmenu-url. Opens with a right-click on the row,
// the keyboard's menu key or Shift+F10, or the row's "⋯" button, which is hidden where there's a mouse. It has
// its final size from the start, with a placeholder for the entries; on phones it's a sheet at the bottom of
// the screen (application.css).
const TIMEOUT = 10000

export default class extends Controller {
  static targets = [ "menu", "frame", "button", "title", "placeholder", "error" ]

  disconnect() {
    this.close()
  }

  open(event) {
    const row = event.target.closest("[data-contextmenu-url]")
    if (!row || !this.element.contains(row)) return

    event.preventDefault()
    this.#openFor(row, { x: event.clientX, y: event.clientY })
  }

  // Browsers send "contextmenu" for the menu key, and for Shift+F10 too, except on macOS.
  openWithKey(event) {
    const row = event.key === "F10" && event.shiftKey && event.target.closest("[data-contextmenu-url]")
    if (!row) return

    event.preventDefault()
    if (!this.menuTarget.hidden) return

    const { left, bottom } = event.target.getBoundingClientRect()
    this.#openFor(row, { x: left, y: bottom })
  }

  toggle({ currentTarget: button }) {
    const row = button.closest("[data-contextmenu-url]")
    if (!this.menuTarget.hidden && this.#row === row) return this.close()

    const { right, bottom } = button.getBoundingClientRect()
    this.#openFor(row, { x: right, y: bottom, alignRight: true })
  }

  loaded() {
    clearTimeout(this.#timeout)
    if (this.menuTarget.hidden) return

    this.#position()
    this.#items[0]?.focus({ preventScroll: true })
  }

  // No connection, or an answer without the menu (an error, signed out).
  failed(event) {
    event?.preventDefault() // or Turbo shows a message of its own
    clearTimeout(this.#timeout)
    this.frameTarget.replaceChildren(this.errorTarget.content.cloneNode(true))
  }

  // Moves the row among its siblings; the list it's in saves the order (sortable_controller.js).
  move({ params }) {
    const row = this.#row
    this.close()
    row.closest("[data-sortable-target~='item']")
      .dispatchEvent(new CustomEvent("sortable:move", { bubbles: true, detail: { direction: params.direction } }))
    row.scrollIntoView({ block: "nearest" })
    this.#focusRow(row)
  }

  close() {
    clearTimeout(this.#timeout)
    this.menuTarget.hidden = true
  }

  closeOnClick(event) {
    if (event.button === 0 && !this.#onButton(event) && !event.target.closest("[data-contextmenu-placeholder]")) this.close()
  }

  // iOS sends no clicks from places that don't react to them.
  closeOnTouch(event) {
    if (event.pointerType === "touch" && !this.#onButton(event) && !this.menuTarget.contains(event.target)) this.close()
  }

  closeOnScroll(event) {
    if (!this.menuTarget.contains(event.target)) this.close()
  }

  keydown(event) {
    if (this.menuTarget.hidden) return

    if (event.key === "Escape") {
      this.close()
      this.#focusRow(this.#row)
    } else if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      event.preventDefault()
      const items = this.#items
      const step = event.key === "ArrowDown" ? 1 : -1
      items.at((items.indexOf(document.activeElement) + step) % items.length)?.focus()
    }
  }

  #row = null
  #timeout = null
  #anchor = { x: 0, y: 0 }

  get #items() {
    return [ ...this.frameTarget.querySelectorAll("a, button:not(:disabled)") ]
  }

  #openFor(row, anchor) {
    this.#row = row
    this.#anchor = anchor
    this.close()

    // A new frame each time, so a late answer for another row has nowhere to go.
    const { contextmenuUrl: url, contextmenuType: type, contextmenuTitle: title } = row.dataset
    const placeholder = this.placeholderTargets.find((template) => template.dataset.type === type)
    const frame = placeholder.content.firstElementChild.cloneNode(true)
    frame.querySelector("[data-contextmenu-title]").textContent = title
    this.menuTarget.replaceChildren(frame)

    this.menuTarget.hidden = false
    this.#position()
    frame.src = url
    this.#timeout = setTimeout(() => this.failed(), TIMEOUT)
  }

  #onButton({ target }) {
    return this.buttonTargets.some((button) => button.contains(target))
  }

  #focusRow(row) {
    const inRow = (element) => row.contains(element)
    const button = this.buttonTargets.find(inRow)
    const target = button?.offsetParent ? button : this.titleTargets.find(inRow)
    target?.focus({ preventScroll: true })
  }

  #position() {
    const { x, y, alignRight } = this.#anchor
    const { offsetWidth: width, offsetHeight: height } = this.menuTarget
    const left = alignRight ? x - width : x
    this.menuTarget.style.setProperty("--contextmenu-left", `${Math.max(0, Math.min(left, window.innerWidth - width))}px`)
    this.menuTarget.style.setProperty("--contextmenu-top", `${Math.max(0, Math.min(y, window.innerHeight - height))}px`)
  }
}
