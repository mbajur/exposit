import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Shared so items can move between lists.
let drag = null

const EVENTS = { pointerdown: "grab", dragstart: "start", dragover: "over", drop: "drop", dragend: "end" }

export default class extends Controller {
  static targets = [ "item" ]
  static values = { group: String, params: Object, axis: { type: String, default: "y" } }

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
  }

  get group() {
    return this.hasGroupValue && this.groupValue ? this.groupValue : this
  }

  grab(event) {
    const handle = event.target.closest("[data-sortable-handle]")
    const item = handle?.closest("[data-sortable-target~='item']")
    if (!this.itemTargets.includes(item)) return

    item.draggable = true
    window.addEventListener("pointerup", () => { if (drag?.item !== item) item.draggable = false }, { once: true })
  }

  start(event) {
    const item = event.target
    if (!this.itemTargets.includes(item)) return

    drag = { item, group: this.group, fromList: this.element, fromIndex: this.itemTargets.indexOf(item) }
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", item.dataset.sortableId)
    item.classList.add("sortable--dragging")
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
