import { Controller } from "@hotwired/stimulus"

// Cmd+click or Ctrl+click selects blocks, Shift+click all from the last one clicked to this one. The menu for them comes from the server, each time the selection changes.
export default class extends Controller {
  static targets = [ "item", "bar", "placeholder", "error" ]
  static values = { url: String }
  static classes = [ "selected" ]

  // Before anything in the block gets the click, or a link would open a new tab.
  click(event) {
    if (!event.metaKey && !event.ctrlKey && !event.shiftKey) return
    const item = this.#itemFor(event)
    if (!item) return

    event.preventDefault()
    event.stopPropagation()
    if (!this.#toggledByContextmenu) this.#select(item, event)
  }

  // Shift+click would also select the text up to there.
  keepText(event) {
    if (event.shiftKey && this.#itemFor(event)) event.preventDefault()
  }

  press(event) {
    this.#primaryPress = event.button === 0
    this.#toggledByContextmenu = false
  }

  // macOS makes a right-click of Ctrl+click, mostly without a "click". A real right-click keeps the browser's menu.
  contextmenu(event) {
    if (!event.ctrlKey || !this.#primaryPress) return
    const item = this.#itemFor(event)
    if (!item) return

    event.preventDefault()
    this.#toggledByContextmenu = true
    this.#select(item, event)
  }

  // Captured, so a menu or dialog that Escape is about to close is still open here, and only that closes.
  escape(event) {
    if (event.key !== "Escape" || !this.#ids.size) return
    if (document.querySelector("dialog[open], details[open], .contextmenu:not([hidden], .contextmenu--dropdown)")) return

    this.clear()
  }

  clear() {
    this.#ids.clear()
    this.#anchor = null
    this.#range = []
    this.#update()
  }

  // After a removal Turbo morphs the page: some blocks may be gone, and the others have lost their mark.
  refresh() {
    if (!this.#ids.size) return

    const present = new Set(this.itemTargets.map(idOf))
    this.#ids = new Set([ ...this.#ids ].filter((id) => present.has(id)))
    this.#update()
  }

  // While an action runs, so that no editor is opened for a block about to go. The page that follows is without it.
  lock() {
    this.element.inert = true
  }

  unlock({ detail: { success } }) {
    if (!success) this.element.inert = false
  }

  // No connection, or an answer without the menu (an error, signed out).
  failed(event) {
    if (event.target !== event.currentTarget) return // an action's form, which stays for another try

    event.preventDefault() // or Turbo shows a message of its own
    event.currentTarget.replaceChildren(this.errorTarget.content.cloneNode(true))
  }

  #ids = new Set()
  #anchor = null // the id a range starts from
  #range = [] // the ids the last Shift+click added
  #primaryPress = false
  #toggledByContextmenu = false

  // Not in the menu phones have for a block, which is inside it.
  #itemFor({ target }) {
    if (target.closest("[data-controller~=dialog]")) return
    return this.itemTargets.find((item) => item.contains(target))
  }

  #select(item, { shiftKey }) {
    const id = idOf(item)
    const ids = this.itemTargets.map(idOf)
    if (shiftKey && ids.includes(this.#anchor)) {
      this.#selectRange(ids, id)
    } else {
      this.#ids.delete(id) || this.#ids.add(id)
      this.#anchor = id
      this.#range = []
    }
    this.#update()
  }

  // Another Shift+click changes where the range ends; what was selected besides it stays.
  #selectRange(ids, id) {
    const [ from, to ] = [ ids.indexOf(this.#anchor), ids.indexOf(id) ].sort((a, b) => a - b)
    this.#range.forEach((added) => this.#ids.delete(added))
    this.#range = ids.slice(from, to + 1).filter((inRange) => !this.#ids.has(inRange))
    this.#range.forEach((added) => this.#ids.add(added))
  }

  #update() {
    for (const item of this.itemTargets) item.classList.toggle(this.selectedClass, this.#ids.has(idOf(item)))

    this.barTarget.hidden = !this.#ids.size
    this.#ids.size ? this.#load() : this.barTarget.replaceChildren()
  }

  // A new frame each time, so a late answer for an earlier selection has nowhere to go. It shows the menu
  // there was until its own is loaded.
  #load() {
    const frame = this.placeholderTarget.content.firstElementChild.cloneNode(true)
    const current = this.barTarget.firstElementChild
    if (current) frame.replaceChildren(...current.childNodes)

    frame.src = `${this.urlValue}?ids=${[ ...this.#ids ].join(",")}`
    this.barTarget.replaceChildren(frame)
  }
}

function idOf(item) {
  return item.dataset.sortableId
}
