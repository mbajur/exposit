import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }

  // So the same file can be picked again.
  reset() {
    this.element.reset()
  }
}
