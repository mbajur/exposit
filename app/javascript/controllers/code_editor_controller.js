import { Controller } from "@hotwired/stimulus"
import { EditorView, basicSetup } from "codemirror"
import { liquid } from "@codemirror/lang-liquid"

// Turns a <textarea> into a CodeMirror editor with Liquid (+ HTML) highlighting:
//
//   <textarea data-controller="code-editor">…</textarea>
//
// The textarea stays in the form (hidden) and is kept in sync, so forms submit as usual
// and still work without JavaScript.
// Custom tags offered in autocompletion next to the standard ones (see Template::FormatTag).
const CUSTOM_TAGS = [
  { label: "format", type: "keyword", detail: "block", info: 'Defines an exhibit format: {% format "name" %}…{% endformat %}' },
  { label: "endformat", type: "keyword" },
  { label: "option_text", type: "keyword", info: 'Text option of a format: {% option_text "name", default: "…", label: "…" %}' },
  { label: "option_enum", type: "keyword", info: 'Choice option of a format: {% option_enum "name", "a", "b", default: "a", label: "…" %}' },
  { label: "option_bool", type: "keyword", info: 'Yes/no option of a format: {% option_bool "name", default: "false", label: "…" %}' }
]

export default class extends Controller {
  connect() {
    this.focus = () => this.view?.focus()
    this.rebuild = () => this.setup()
    this.element.labels.forEach((label) => label.addEventListener("click", this.focus))
    // A Turbo morph refresh (e.g. redirecting back here after save) keeps this textarea, so
    // Stimulus doesn't reconnect, but it strips the editor DOM and un-hides the textarea.
    // Rebuild from the morphed textarea's (fresh) value once the whole morph is done; doing it
    // per element is too early, as the morph would then remove the new editor as unknown DOM.
    document.addEventListener("turbo:morph", this.rebuild)
    this.setup()
  }

  disconnect() {
    document.removeEventListener("turbo:morph", this.rebuild)
    this.element.labels.forEach((label) => label.removeEventListener("click", this.focus))
    this.teardown()
    this.element.hidden = false
  }

  setup() {
    const textarea = this.element
    this.teardown()

    // Turbo's page cache snapshots the editor's DOM; drop a stale copy when restoring.
    if (textarea.nextElementSibling?.matches("[data-code-editor-view]")) textarea.nextElementSibling.remove()

    this.view = new EditorView({
      doc: textarea.value,
      extensions: [
        basicSetup,
        liquid({ tags: CUSTOM_TAGS }),
        EditorView.lineWrapping,
        EditorView.contentAttributes.of({ "aria-label": textarea.labels[0]?.textContent || "Code" }),
        EditorView.updateListener.of((update) => {
          if (update.docChanged) textarea.value = update.state.doc.toString()
        })
      ]
    })
    this.view.dom.dataset.codeEditorView = ""

    textarea.after(this.view.dom)
    textarea.hidden = true
  }

  teardown() {
    this.view?.destroy()
    this.view?.dom.remove()
    this.view = null
  }
}
