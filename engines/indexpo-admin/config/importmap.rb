
pin "indexpo/admin/application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from Indexpo::Admin::Engine.root.join("app/javascript/indexpo/admin/controllers"), under: "indexpo/admin/controllers"
pin "lexxy", to: "lexxy.js"
pin "@rails/activestorage", to: "activestorage.esm.js"
pin "@codemirror/lang-liquid", to: "@codemirror--lang-liquid.js" # @6.3.4
pin "codemirror" # @6.0.2
pin "@codemirror/autocomplete", to: "@codemirror--autocomplete.js" # @6.20.4
pin "@codemirror/commands", to: "@codemirror--commands.js" # @6.11.2
pin "@codemirror/lang-css", to: "@codemirror--lang-css.js" # @6.3.1
pin "@codemirror/lang-html", to: "@codemirror--lang-html.js" # @6.4.12
pin "@codemirror/lang-javascript", to: "@codemirror--lang-javascript.js" # @6.2.5
pin "@codemirror/language", to: "@codemirror--language.js" # @6.13.1
pin "@codemirror/lint", to: "@codemirror--lint.js" # @6.9.8
pin "@codemirror/search", to: "@codemirror--search.js" # @6.7.3
pin "@codemirror/state", to: "@codemirror--state.js" # @6.7.6
pin "@codemirror/streamparser", to: "@codemirror--streamparser.js" # @6.0.0
pin "@codemirror/view", to: "@codemirror--view.js" # @6.44.2
pin "@lezer/common", to: "@lezer--common.js" # @1.5.7
pin "@lezer/css", to: "@lezer--css.js" # @1.3.9
pin "@lezer/highlight", to: "@lezer--highlight.js" # @1.2.5
pin "@lezer/html", to: "@lezer--html.js" # @1.3.13
pin "@lezer/javascript", to: "@lezer--javascript.js" # @1.5.7
pin "@lezer/lr", to: "@lezer--lr.js" # @1.4.13
pin "@marijn/find-cluster-break", to: "@marijn--find-cluster-break.js" # @1.0.4
pin "crelt" # @1.0.7
pin "style-mod" # @4.1.5
pin "w3c-keyname" # @2.2.8
