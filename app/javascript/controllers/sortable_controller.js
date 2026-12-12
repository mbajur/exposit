import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Drag & drop reordering using native HTML5 drag and drop. Render lists with the
// `sortable_list_tag` / `sortable_item_tag` helpers (SortableHelper):
//
//   <ol data-controller="sortable"
//       data-sortable-group-value="section-items"          (optional)
//       data-sortable-params-value='{"section_id": 3}'      (optional)
//       data-sortable-axis-value="x">                      (optional, "x" for rows/wrapping grids)
//     <li data-sortable-target="item" data-sortable-id="<record id>" data-sortable-url="<PATCH endpoint>">
//       <span data-sortable-handle>[m]</span> …
//     </li>
//   </ol>
//
// - Items are dragged only by their handle: pressing it makes the item draggable until
//   the drag ends or the pointer is released, so links/videos inside items work normally.
// - Lists sharing a `group` exchange items; a list without a group only sorts itself.
// - Lists can be nested (e.g. sections containing items) as long as their groups differ.
// - After a drop it PATCHes `position` as JSON understood by the positioning gem
//   ({"after": <id of the previous item>} or {"after": null} for the top), merged with the
//   destination list's `params` (e.g. section_id when moved into another section).
// - Dispatches "sortable:moved" on success; on failure restores the server's order.

// Shared by all lists on the page so an item can travel between lists.
let drag = null

// Listeners are attached directly rather than via data-action: Stimulus skips actions whose
// event target is inside a nested controller of the same identifier, but an outer list
// must still see drags passing over inner lists (e.g. a section dragged over items).
const EVENTS = { pointerdown: "grab", dragstart: "start", dragover: "over", drop: "drop", dragend: "end" }

export default class extends Controller {
  static targets = [ "item" ]
  static values = { group: String, params: Object, axis: { type: String, default: "y" } }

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

  // pointerdown on a handle of one of this list's items arms that item for dragging.
  grab(event) {
    const handle = event.target.closest("[data-sortable-handle]")
    const item = handle?.closest("[data-sortable-target~='item']")
    if (!this.itemTargets.includes(item)) return

    item.draggable = true
    window.addEventListener("pointerup", () => { if (drag?.item !== item) item.draggable = false }, { once: true })
  }

  start(event) {
    // The drag source is the draggable element itself; ignore drags of nested lists' items.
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
      // Hovering an empty list or the space around its items: drop at the end.
      this.element.append(drag.item)
    }
  }

  drop(event) {
    if (drag && drag.group === this.group) event.preventDefault()
  }

  // dragend fires on the item, so it's handled by whichever list now contains it.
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

  // Put everything back to the server's order.
  #restore() {
    const frame = this.element.closest("turbo-frame")
    if (frame?.src) {
      frame.reload()
    } else {
      Turbo.visit(window.location.href, { action: "replace" })
    }
  }

  // Closest ancestor that is one of *this* list's items (skipping nested lists' items).
  #itemFor(element) {
    for (let node = element; node && node !== this.element; node = node.parentElement) {
      if (this.itemTargets.includes(node)) return node
    }
    return null
  }
}
