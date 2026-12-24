import { Controller } from "@hotwired/stimulus"

// Turbo only preserves window scroll, so the columns' positions are carried across renders here.
// The panel's is only restored when the same page is re-rendered (e.g. after saving).
const saved = {}

export default class extends Controller {
  static targets = [ "tree", "panel" ]

  connect() {
    this.restore()
  }

  // The address on the way out can already be the next page's (browser back), hence this.location.
  remember() {
    // Phones hide the tree behind the panel, where a change of its height can move it.
    this.treeHidden = getComputedStyle(this.treeTarget).visibility === "hidden"
    saved.location = this.location
    if (!this.treeHidden) saved.tree = this.treeTarget.scrollTop
    saved.panel = this.panelTarget.scrollTop
  }

  restore() {
    this.location = location.href
    if (saved.location === undefined) return

    this.treeTarget.scrollTop = saved.tree ?? 0
    if (saved.location === this.location) this.panelTarget.scrollTop = this.#hiddenMessage ? 0 : saved.panel
  }

  frameLoaded(event) {
    if (event.target !== this.panelTarget) return

    this.location = location.href
    this.panelTarget.scrollTop = 0
    if (this.treeHidden) this.treeTarget.scrollTop = saved.tree ?? 0
  }

  // On phones what a save says is far above its button.
  get #hiddenMessage() {
    return window.matchMedia("(width < 48rem)").matches && this.panelTarget.querySelector("[role=status], [role=alert]")
  }
}
