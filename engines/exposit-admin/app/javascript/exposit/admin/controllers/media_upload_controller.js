import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { DirectUpload } from "@rails/activestorage"

const STATUS = { queued: "Waiting…", uploading: "Uploading…", saving: "Saving…" }

let uploadCount = 0

// Queues the picked files and direct-uploads up to `concurrency` at a time. Each finished upload is
// posted to the form's action as the blob's signed id; the turbo stream reply adds the block and
// removes (or, on error, replaces) the file's row in the queue.
export default class extends Controller {
  static targets = [ "input", "queue", "template" ]
  static values = { concurrency: { type: Number, default: 3 } }

  connect() {
    this.pending = []
    this.active = 0
  }

  disconnect() {
    this.pending = []
  }

  add() {
    const accepted = this.inputTarget.accept.split(",").filter(Boolean)

    for (const file of this.inputTarget.files) {
      const row = this.#buildRow(file)
      this.queueTarget.append(row)

      if (accepted.length && !accepted.includes(file.type)) {
        this.#fail(row, "File type isn't supported")
      } else {
        this.pending.push({ file, row })
      }
    }

    // So the same files can be picked again.
    this.inputTarget.value = ""
    this.#next()
  }

  dismiss({ target }) {
    target.closest(".media-upload-item")?.remove()
  }

  #next() {
    while (this.active < this.concurrencyValue && this.pending.length) {
      const job = this.pending.shift()
      this.active++
      this.#process(job).finally(() => {
        this.active--
        this.#next()
      })
    }

    this.element.setAttribute("aria-busy", this.active > 0)
  }

  async #process({ file, row }) {
    try {
      this.#setState(row, "uploading")
      const blob = await this.#upload(file, row)
      this.#setState(row, "saving")
      await this.#createBlock(blob.signed_id, row.id)
    } catch (error) {
      this.#fail(row, error.message)
    }
  }

  #upload(file, row) {
    const progress = row.querySelector("progress")
    const upload = new DirectUpload(file, this.inputTarget.dataset.directUploadUrl, {
      directUploadWillStoreFileWithXHR(xhr) {
        xhr.upload.addEventListener("progress", ({ loaded, total, lengthComputable }) => {
          if (lengthComputable) progress.value = loaded / total
        })
      }
    })

    return new Promise((resolve, reject) => {
      upload.create((error, blob) => error ? reject(new Error(error)) : resolve(blob))
    })
  }

  async #createBlock(signedId, uploadId) {
    // The form's own fields carry the authenticity token.
    const body = new FormData(this.element)
    body.delete(this.inputTarget.name)
    body.set("media[file]", signedId)
    body.set("upload_id", uploadId)

    const response = await fetch(this.element.action, {
      method: "POST",
      body,
      headers: { Accept: "text/vnd.turbo-stream.html" }
    })

    if (response.headers.get("Content-Type")?.startsWith("text/vnd.turbo-stream.html")) {
      Turbo.renderStreamMessage(await response.text())
    } else {
      throw new Error(`Couldn't save (${response.status})`)
    }
  }

  #buildRow(file) {
    const row = this.templateTarget.content.firstElementChild.cloneNode(true)
    row.id = `upload_${Date.now()}_${++uploadCount}`
    row.querySelector(".media-upload-item__name").textContent = file.name
    this.#setState(row, "queued")
    return row
  }

  #setState(row, state, message = STATUS[state]) {
    row.dataset.state = state
    row.querySelector(".media-upload-item__status").textContent = message
  }

  #fail(row, message) {
    this.#setState(row, "failed", message)
  }
}
