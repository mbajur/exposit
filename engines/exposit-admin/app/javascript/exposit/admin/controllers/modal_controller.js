import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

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

  dismiss() {
    this.dirty = false
    if (this.element.open) this.element.close()
    this.#reset()
  }

  submitted(event) {
    if (event.detail.success) this.dirty = true
  }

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
