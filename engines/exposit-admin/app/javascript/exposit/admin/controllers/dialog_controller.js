import { Controller } from "@hotwired/stimulus"

// A modal <dialog> and the button that opens it.
export default class extends Controller {
  static targets = [ "dialog" ]

  disconnect() {
    this.close()
  }

  open() {
    this.dialogTarget.showModal()
  }

  close() {
    this.dialogTarget.close()
  }

  // A click on the dialog element itself (not its contents) is a click on the backdrop.
  closeOnBackdrop(event) {
    if (event.target === this.dialogTarget) this.close()
  }
}
