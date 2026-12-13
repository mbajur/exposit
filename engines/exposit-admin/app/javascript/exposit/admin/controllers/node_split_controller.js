import { Controller } from "@hotwired/stimulus"

// Turbo only preserves window scroll, so the columns' positions are carried across renders here.
// The panel's is only restored when the same page is re-rendered (e.g. after saving).
const saved = {}

export default class extends Controller {
  static targets = [ "tree", "panel" ]

  connect() {
    this.restore()
  }

  remember() {
    saved.location = location.href
    saved.tree = this.treeTarget.scrollTop
    saved.panel = this.panelTarget.scrollTop
  }

  restore() {
    if (saved.location === undefined) return

    this.treeTarget.scrollTop = saved.tree
    if (saved.location === location.href) this.panelTarget.scrollTop = saved.panel
  }

  scrollPanelToTop(event) {
    if (event.target === this.panelTarget) this.panelTarget.scrollTop = 0
  }
}
