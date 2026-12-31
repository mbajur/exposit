import { Controller } from "@hotwired/stimulus"
import { EditorView, basicSetup } from "codemirror"
import { liquid } from "@codemirror/lang-liquid"

const CUSTOM_TAGS = [
  { label: "format", type: "keyword", detail: "block", info: 'Defines an exhibit format: {% format "name" %}…{% endformat %}' },
  { label: "endformat", type: "keyword" },
  { label: "option_text", type: "keyword", info: 'Text option of a format: {% option_text "name", default: "…", label: "…" %}' },
  { label: "option_rich_text", type: "keyword", info: 'Rich text option of a format: {% option_rich_text "name", default: "<p>…</p>", label: "…" %}' },
  { label: "option_enum", type: "keyword", info: 'Choice option of a format: {% option_enum "name", "a", "b", default: "a", label: "…" %}' },
  { label: "option_bool", type: "keyword", info: 'Yes/no option of a format: {% option_bool "name", default: "false", label: "…" %}' },
  { label: "paginate", type: "keyword", detail: "block", info: "Splits blocks over several pages: {% paginate page.blocks by 24 %}…{% endpaginate %}" },
  { label: "endpaginate", type: "keyword" }
]

export default class extends Controller {
  connect() {
    this.focus = () => this.view?.focus()
    this.rebuild = () => this.setup()
    this.element.labels.forEach((label) => label.addEventListener("click", this.focus))
    // A morph keeps the textarea (no reconnect) but strips the editor, so rebuild once it's done.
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
