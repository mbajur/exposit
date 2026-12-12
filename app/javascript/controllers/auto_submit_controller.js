import { Controller } from "@hotwired/stimulus"

// Submits the form as soon as a field changes, e.g. a file input once a file is picked:
//
//   <form data-controller="auto-submit" data-action="turbo:submit-end->auto-submit#reset">
//     <input type="file" data-action="auto-submit#submit">
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }

  // Clears the fields once the request is done, so e.g. the same file can be picked again
  // (a morph refresh would otherwise keep the old value).
  reset() {
    this.element.reset()
  }
}
