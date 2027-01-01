// Tells the server (Ahoy::Store) about each page shown. Nothing is stored in the browser.
import RAILS_ASSET_URL("/ahoy.js")

// Before Ahoy starts, which it does once this script is through. Without cookies it makes no visits of its
// own accord, only the events below are sent.
ahoy.configure({ cookies: false })

function countView(referrer) {
  ahoy.track("$view", { page: location.pathname, referrer })
}

// A page the browser loads ahead counts once it's opened.
if (document.prerendering) {
  document.addEventListener("prerenderingchange", () => countView(document.referrer), { once: true })
} else {
  countView(document.referrer)
}

// For templates with Turbo, which shows the next pages without loading this again. Going back to a page isn't
// another view, as it isn't when browsers do it themselves. document.referrer stays the first page's.
let visiting = false
addEventListener("turbo:visit", (event) => { visiting = event.detail.action !== "restore" })
addEventListener("turbo:load", () => {
  if (visiting) countView()
  visiting = false
})
