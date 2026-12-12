import { Controller } from "@hotwired/stimulus"

// Keeps a link's `format_key` query param in sync with a format <select>, so e.g. the
// format options modal shows the options of the format picked in the form, even unsaved.
//
//   <div data-controller="format-options-link">
//     <select data-format-options-link-target="select" data-action="format-options-link#update">
//     <a data-format-options-link-target="link" href="/studio/exhibits/1/options/edit">
export default class extends Controller {
  static targets = [ "select", "link" ]

  connect() {
    this.update()
  }

  update() {
    if (!this.hasSelectTarget || !this.hasLinkTarget) return

    const url = new URL(this.linkTarget.href)
    url.searchParams.set("format_key", this.selectTarget.value) // blank = template default
    this.linkTarget.href = url.toString()
  }
}
