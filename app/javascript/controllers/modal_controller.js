import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Drives the global <dialog> wrapping <turbo-frame id="modal">.
//
// - Opens whenever content loads into the frame (links/forms with data-turbo-frame="modal").
// - Navigation inside the frame stays in the modal.
// - Closes via the close button, Escape, or clicking the backdrop.
// - If any form inside the modal was submitted successfully, the underlying page is
//   refreshed (morphed) when the modal closes so it reflects the changes.
// - A server can close it after a successful save with the `close_modal` Turbo Stream action:
//   render turbo_stream: turbo_stream.action(:close_modal, "modal")
//   This does NOT refresh the page underneath (so unsaved edits there survive); add
//   turbo_stream.refresh to the response when the page shows what was changed.

Turbo.StreamActions.close_modal = function () {
  document.dispatchEvent(new CustomEvent("modal:close"))
}

export default class extends Controller {
  static targets = [ "frame" ]

  open() {
    if (!this.element.open) this.element.showModal()
  }

  close() {
    this.element.close()
  }

  // Close without refreshing (e.g. before Turbo caches the page on navigation).
  dismiss() {
    this.dirty = false
    if (this.element.open) this.element.close()
    this.#reset()
  }

  submitted(event) {
    if (event.detail.success) this.dirty = true
  }

  // Something changed without a form submission (e.g. drag & drop reordering).
  changed() {
    this.dirty = true
  }

  clickOutside(event) {
    // Clicks on the ::backdrop target the <dialog> itself; content is wrapped in the frame.
    if (event.target === this.element) this.close()
  }

  closed() {
    this.#reset()

    if (this.dirty) {
      this.dirty = false
      Turbo.visit(window.location.href, { action: "replace" })
    }
  }

  #reset() {
    // Removing src lets the same link load fresh content next time.
    this.frameTarget.removeAttribute("src")
    this.frameTarget.innerHTML = ""
  }
}
