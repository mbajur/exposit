import { Controller } from "@hotwired/stimulus"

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
