import { Controller } from "@hotwired/stimulus";

// Also read by the server (NodesHelper#folded_node_ids), so folded nodes render folded.
// Path is "/" because after a Turbo visit document.cookie is matched against the first loaded URL.
const COOKIE = "admin_tree_folded";

export default class extends Controller {
  static targets = ["toggle", "content"];
  static values = { id: Number };

  connect() {
    this.render(foldedIds().has(this.idValue));
  }

  toggle() {
    const fold = this.toggleTarget.getAttribute("aria-expanded") === "true";
    this.render(fold);

    const ids = foldedIds();
    fold ? ids.add(this.idValue) : ids.delete(this.idValue);
    saveFoldedIds(ids);
  }

  render(fold) {
    for (const content of this.contentTargets) content.hidden = fold;
    this.toggleTarget.setAttribute("aria-expanded", String(!fold));
  }
}

function foldedIds() {
  const value = document.cookie
    .split("; ")
    .find((pair) => pair.startsWith(`${COOKIE}=`))
    ?.split("=")[1];
  return new Set(
    decodeURIComponent(value || "")
      .split(",")
      .map(Number)
      .filter(Boolean),
  );
}

function saveFoldedIds(ids) {
  const value = encodeURIComponent([...ids].join(","));
  document.cookie = `${COOKIE}=${value}; path=/; max-age=${60 * 60 * 24 * 365}; samesite=lax`;
}
