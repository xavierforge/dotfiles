// Back and forth between the two most recently shown spaces, like Alt+Tab.
// Command: space-toggle.back (bound to alt-` in keys.json).
//
// Lives in a kept, zero-size overlay window (key "space-toggle"), so it comes
// back on every Herdr start with no layout change. Kept windows belong to the
// layout they were opened in: run "Space toggle: on / off" once per layout.
//
// History is a most-recent-first list of space ids, updated from render(),
// which Herdr reruns whenever spaces() changes. So every switch counts, however
// it happened, with no timer. It is saved in localStorage across restarts.
import { View, div } from "gpui-kit";
import { spaces, run, nextCommand, checking } from "herdr";

const STORE = "mru";
const MAX = 12;

export default class SpaceToggle extends View {
  init(_props, cx) {
    this.mru = [];
    try {
      const saved = JSON.parse(localStorage.getItem(STORE) ?? "[]");
      if (Array.isArray(saved)) this.mru = saved.filter((id) => typeof id === "string");
    } catch (_e) {}
    this.track();
    if (checking()) return;
    cx.spawn(async () => {
      for (;;) {
        const command = await nextCommand();
        if (command === "back") this.back();
      }
    });
  }

  // Move the shown space to the front of the history.
  track() {
    const shown = spaces().find((s) => s.active)?.id;
    if (!shown || this.mru[0] === shown) return;
    this.mru = [shown, ...this.mru.filter((id) => id !== shown)].slice(0, MAX);
    if (!checking()) localStorage.setItem(STORE, JSON.stringify(this.mru));
  }

  // Show the most recent other space that still exists. Closed spaces (or a
  // machine that is offline right now) are skipped, not forgotten; with no
  // candidate this does nothing.
  back() {
    this.track();
    const live = new Set(spaces().map((s) => s.id));
    const target = this.mru.slice(1).find((id) => live.has(id));
    if (target) run("space.select", { id: target });
  }

  render() {
    this.track();
    return div().id("space-toggle").size(0);
  }
}
