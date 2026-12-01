// tmux-style prefix key. keys.json binds ctrl-s to "mod.open:prefix"; this
// popup takes the keyboard, runs the command for the next key, and closes.
// Any unknown key (or Esc) just closes it. `r` enters resize mode, which
// stays open: h/j/k/l move the focused pane's border, Esc/Enter leaves.
// `M` lists the machines: a number goes to that machine, to the space last
// left there (else its first one). Only a machine with no space gets a new one.
//
// To change a binding, edit BINDINGS: [key, label, command, args].
// A key is the character it types ("|", "X") or a named key ("tab").
// The popup's hints are built from BINDINGS, so they follow any edit.

import { View, div } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { run, props, closeOverlay, theme, machines, spaces } from "herdr";

const BINDINGS = [
  ["|", "split right", "pane.split", { direction: "right" }],
  ["_", "split down", "pane.split", { direction: "down" }],
  ["h", "pane left", "pane.go", { direction: "left" }],
  ["j", "pane down", "pane.go", { direction: "down" }],
  ["k", "pane up", "pane.go", { direction: "up" }],
  ["l", "pane right", "pane.go", { direction: "right" }],
  ["x", "close pane", "pane.close", {}],
  ["z", "zoom pane", "pane.zoom", {}],
  ["P", "rename pane", "pane.rename", {}],
  ["c", "new tab", "tab.new", {}],
  ["n", "next tab", "tab.next", {}],
  ["p", "prev tab", "tab.prev", {}],
  [",", "rename tab", "tab.rename", {}],
  ["X", "close tab", "tab.close", {}],
  ["N", "new space", "space.new", {}],
  ["W", "rename space", "space.rename", {}],
  ["D", "close space", "space.close", {}],
  ["w", "go to…", "mod.open", { name: "picker" }],
  ["b", "sidebar", "layout.toggle", { id: "sidebar" }],
  ["s", "settings", "app.settings", {}],
  ["?", "help", "app.help", {}],
  ...[1, 2, 3, 4, 5, 6, 7, 8, 9].map((i) => [String(i), `space ${i}`, "space.select", { index: i }]),
];

// One hint per BINDINGS row, except that a run of three or more rows with the
// same command (h/j/k/l, 1 to 9) becomes a single hint labelled with the words
// the rows share, to keep the popup compact. `r` and `M` open modes rather
// than run a command, so they are appended by hand.
function sharedWords(labels) {
  const words = labels[0].split(" ");
  let n = 0;
  while (n < words.length && labels.every((l) => l.split(" ")[n] === words[n])) n++;
  return words.slice(0, n).join(" ") || labels[0];
}

function bindingHints() {
  const hints = [];
  for (let i = 0; i < BINDINGS.length; ) {
    let j = i + 1;
    while (j < BINDINGS.length && BINDINGS[j][2] === BINDINGS[i][2]) j++;
    const group = BINDINGS.slice(i, j);
    if (group.length < 3) {
      for (const [key, label] of group) hints.push([key, label]);
    } else {
      const keys = group.map(([key]) => key);
      const digits = keys.every((k) => /^[0-9]$/.test(k));
      hints.push([digits ? `${keys[0]}-${keys[keys.length - 1]}` : keys.join(" "), sharedWords(group.map(([, label]) => label))]);
    }
    i = j;
  }
  return hints;
}

const PREFIX_HINTS = [...bindingHints(), ["r", "resize"], ["M", "machine"]];

const RESIZE = { h: "left", j: "down", k: "up", l: "right", left: "left", down: "down", up: "up", right: "right" };
const MODIFIER_KEYS = new Set(["shift", "control", "ctrl", "alt", "cmd", "super", "meta", "platform", "function", "fn", "capslock", ""]);

// Shifted keys arrive either as the character they type or as shift + the
// unshifted key, depending on platform and layout: accept both (US layout).
const UNSHIFTED = { "\\": "|", "-": "_", "/": "?", ",": "<", ".": ">" };

function pressed(e) {
  const m = e.modifiers ?? {};
  if (m.control || m.alt || m.platform) return null;
  if (e.key_char && e.key_char.length === 1 && e.key_char !== " ") return e.key_char;
  const k = e.key ?? "";
  if (!m.shift) return k;
  if (k.length === 1 && k >= "a" && k <= "z") return k.toUpperCase();
  return UNSHIFTED[k] ?? k;
}

export default class Prefix extends View {
  init(_props, cx) {
    this.mode = "prefix";
    this.handle = cx.focus_handle();
    this.handle.focus();
  }

  close() {
    closeOverlay(props()?.overlay);
  }

  // name: null for this computer, else a machine from `hc machine ls`.
  goToMachine(name) {
    const all = spaces();
    const here = all.find((s) => s.active);
    if (here) {
      if ((here.machine ?? null) === name) return;
      // Remember where we were, to come back to it.
      localStorage.setItem(`last:${here.machine ?? ""}`, here.id);
    }
    const there = all.filter((s) => (s.machine ?? null) === name);
    const last = localStorage.getItem(`last:${name ?? ""}`);
    const target = there.find((s) => s.id === last) ?? there[0];
    if (target) run("space.select", { id: target.id });
    else run("space.new", { machine: name ?? "" });
  }

  key(e, cx) {
    if (MODIFIER_KEYS.has(e.key ?? "")) return;
    cx.stop_propagation();

    if (this.mode === "resize") {
      const direction = RESIZE[e.key];
      if (direction) run("pane.resize", { direction });
      else this.close();
      return;
    }

    const k = pressed(e);
    if (this.mode === "machine") {
      const m = machines()[Number(k) - 1];
      this.close();
      if (m && m.layout !== "unavailable") this.goToMachine(m.name);
      return;
    }
    if (k === "M") {
      this.mode = "machine";
      cx.notify();
      return;
    }
    if (k === "r") {
      this.mode = "resize";
      cx.notify();
      return;
    }
    const hit = BINDINGS.find(([key]) => key === k);
    this.close();
    if (hit) run(hit[2], hit[3]);
  }

  render(cx) {
    const t = theme();
    const resize = this.mode === "resize";
    const hint = (key, label) =>
      h_flex().gap(5).items_center()
        .child(div().px(5).rounded(4).bg(t.raised).text_color(t.foreground).child(key))
        .child(div().text_color(t.muted).child(label));
    const hints = resize
      ? [["h j k l", "move the border"], ["Esc", "done"]]
      : this.mode === "machine"
      ? machines().slice(0, 9).map((m, i) => [String(i + 1), (m.name ?? "this computer") + (m.layout === "unavailable" ? " (offline)" : "")])
      : PREFIX_HINTS;
    return v_flex()
      .id("prefix")
      .track_focus(this.handle)
      .on_key_down((e, cx) => this.key(e, cx))
      .size_full()
      .p(12)
      .gap(10)
      .rounded(8)
      .bg(t.popover)
      .text_size(12)
      .child(
        h_flex().items_center().justify_between()
          .child(div().text_size(13).font_semibold().text_color(t.accent).child(resize ? "RESIZE" : this.mode === "machine" ? "GO TO MACHINE" : "PREFIX"))
          .child(div().text_size(11).text_color(t.dim).child("Esc")),
      )
      .child(h_flex().flex_wrap().gap(10).children(hints.map(([k, l]) => hint(k, l))));
  }
}
