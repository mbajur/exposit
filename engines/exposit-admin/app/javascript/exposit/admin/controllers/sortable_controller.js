import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Shared so items can move between lists.
let drag = null

const EVENTS = { pointerdown: "grab", dragstart: "start", dragover: "over", drop: "drop", dragend: "end", "sortable:move": "move" }

const PHONE = "(width < 48rem)"

// How close to the edge of the scrolling column a finger scrolls it, and by how much per frame.
const SCROLL_EDGE = 60
const SCROLL_STEP = 8

const preventDefault = (event) => event.preventDefault()

export default class extends Controller {
  static targets = [ "item" ]
  static values = { group: String, params: Object, axis: { type: String, default: "y" }, touch: Boolean }

  // Not data-action: Stimulus skips events from nested controllers of the same identifier.
  connect() {
    this.listeners = Object.entries(EVENTS).map(([ type, method ]) => {
      const listener = this[method].bind(this)
      this.element.addEventListener(type, listener)
      return [ type, listener ]
    })
  }

  disconnect() {
    this.listeners.forEach(([ type, listener ]) => this.element.removeEventListener(type, listener))
    this.#stopTouch?.()
  }

  // Keeps iOS from taking a long press on the handle for its own (selecting text, the magnifier). Only on
  // the handles, as the browser can't scroll before such a listener has run.
  itemTargetConnected(item) {
    if (this.touchValue) item.querySelector("[data-sortable-handle]")?.addEventListener("touchstart", preventDefault, { passive: false })
  }

  get group() {
    return this.hasGroupValue && this.groupValue ? this.groupValue : this
  }

  grab(event) {
    const handle = event.target.closest("[data-sortable-handle]")
    const item = handle?.closest("[data-sortable-target~='item']")
    if (!this.itemTargets.includes(item)) return

    if (event.pointerType === "touch") {
      if (this.touchValue) return this.#startTouch(event, item)
      if (window.matchMedia(PHONE).matches) return
    }

    item.draggable = true
    window.addEventListener("pointerup", () => { if (drag?.item !== item) item.draggable = false }, { once: true })
  }

  start(event) {
    const item = event.target
    if (!this.itemTargets.includes(item)) return

    this.#pickUp(item)
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", item.dataset.sortableId)
  }

  over(event) {
    if (!drag || drag.group !== this.group) return
    event.preventDefault()
    event.dataTransfer.dropEffect = "move"

    const target = this.#itemFor(event.target)
    if (target) {
      if (target === drag.item) return
      const rect = target.getBoundingClientRect()
      const after = this.axisValue === "x"
        ? event.clientX > rect.left + rect.width / 2
        : event.clientY > rect.top + rect.height / 2
      after ? target.after(drag.item) : target.before(drag.item)
    } else if (!this.itemTargets.includes(drag.item)) {
      this.element.append(drag.item)
    }
  }

  drop(event) {
    if (drag && drag.group === this.group) event.preventDefault()
  }

  end() {
    if (!drag || !this.itemTargets.includes(drag.item)) return

    const { item, fromList, fromIndex } = drag
    drag = null
    item.draggable = false
    item.classList.remove("sortable--dragging")

    const movedList = fromList !== this.element
    if (movedList || this.itemTargets.indexOf(item) !== fromIndex) this.#save(item, movedList)
  }

  // Sent to an item, with detail.direction "up" or "down".
  move({ target: item, detail: { direction } }) {
    const items = this.itemTargets
    const index = items.indexOf(item)
    if (index === -1) return

    const sibling = items[direction === "up" ? index - 1 : index + 1]
    if (!sibling) return

    direction === "up" ? sibling.before(item) : sibling.after(item)
    this.#save(item, false)
  }

  #pickUp(item) {
    drag = { item, group: this.group, fromList: this.element, fromIndex: this.itemTargets.indexOf(item) }
    item.classList.add("sortable--dragging")
  }

  // Fingers: browsers' own drag and drop doesn't work reliably with touch. The handle needs touch-action: none.
  #startTouch({ pointerId, clientX, clientY }, item) {
    if (drag) return

    const nextItem = item.nextElementSibling
    const scroller = this.#scroller
    const listeners = new AbortController()
    const point = { x: clientX, y: clientY }
    let frame

    this.#pickUp(item)
    // Not the handle: it leaves the page for a moment each time the item moves, which would end the capture.
    this.element.setPointerCapture(pointerId)

    const scroll = () => {
      const { top, bottom } = scroller.getBoundingClientRect()
      const step = point.y < top + SCROLL_EDGE ? -SCROLL_STEP : point.y > bottom - SCROLL_EDGE ? SCROLL_STEP : 0
      if (step) {
        scroller.scrollBy(0, step)
        this.#takePlaceAt(point)
      }
      frame = requestAnimationFrame(scroll)
    }
    frame = requestAnimationFrame(scroll)

    this.#stopTouch = () => {
      cancelAnimationFrame(frame)
      listeners.abort()
      this.#stopTouch = null
      if (drag?.item === item) {
        // Not dropped, so back to where it was.
        item.classList.remove("sortable--dragging")
        this.element.insertBefore(item, nextItem)
        drag = null
      }
    }

    const on = (type, listener) => this.element.addEventListener(type, (event) => {
      if (event.pointerId === pointerId) listener(event)
    }, { signal: listeners.signal })

    const follow = (event) => {
      point.x = event.clientX
      point.y = event.clientY
      this.#takePlaceAt(point)
    }
    on("pointermove", follow)
    on("pointerup", (event) => {
      follow(event)
      this.end()
      this.#stopTouch()
    })
    on("pointercancel", () => this.#stopTouch())
    window.addEventListener("contextmenu", (event) => event.preventDefault(), { signal: listeners.signal })
  }

  // The dragged item takes the place of the one under the finger.
  #takePlaceAt({ x, y }) {
    const target = this.#itemFor(document.elementFromPoint(x, y))
    if (!target || target === drag.item) return

    const items = this.itemTargets
    items.indexOf(target) > items.indexOf(drag.item) ? target.after(drag.item) : target.before(drag.item)
  }

  #stopTouch = null

  get #scroller() {
    for (let node = this.element; node; node = node.parentElement) {
      if (/auto|scroll/.test(getComputedStyle(node).overflowY)) return node
    }
    return document.scrollingElement
  }

  async #save(item, movedList) {
    const items = this.itemTargets
    const previous = items[items.indexOf(item) - 1]
    const position = JSON.stringify({ after: previous ? Number(previous.dataset.sortableId) : null })

    try {
      const response = await fetch(item.dataset.sortableUrl, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "Accept": "text/plain",
          "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content
        },
        body: JSON.stringify({ ...this.paramsValue, position })
      })
      if (!response.ok) throw new Error(`Reorder failed: ${response.status}`)

      this.dispatch("moved", { detail: { item, movedList } })
    } catch (error) {
      console.error(error)
      this.#restore()
    }
  }

  #restore() {
    const frame = this.element.closest("turbo-frame")
    if (frame?.src) {
      frame.reload()
    } else {
      Turbo.visit(window.location.href, { action: "replace" })
    }
  }

  #itemFor(element) {
    for (let node = element; node && node !== this.element; node = node.parentElement) {
      if (this.itemTargets.includes(node)) return node
    }
    return null
  }
}
