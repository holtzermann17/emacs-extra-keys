# extra-keys.el

A row of buttons in the Emacs tab bar, like the extra keys row in the
[Termux](https://termux.dev) terminal app:

```
 ESC  TAB  ←  ↓  ↑  →  Ctrl  Meta  Shift  Super  Hyper
```

ESC, TAB and the arrows send their key. The modifiers are sticky: click
**Shift** and let go, then type `x`, and you get `X`; click **Ctrl** then `x`
and you get `C-x`. Click several modifiers in turn to combine them
(Ctrl, Meta, `x` gives `C-M-x`). A pending modifier stays highlighted until it
is used.

It is meant for [Emacs on Android](https://www.gnu.org/software/emacs/manual/html_node/emacs/Android.html)
with the on-screen keyboard, where Ctrl and Meta are otherwise out of reach,
but it works in any graphical Emacs 28.1 or later.

## Install

Clone the repository and add it to your `load-path`:

```elisp
(add-to-list 'load-path "~/.emacs.d/site-lisp/emacs-extra-keys")
(require 'extra-keys)
(extra-keys-mode 1)
```

On Android you can clone with git from
[Termux](https://github.com/gsilvers/emacs-termux-builder) if your Emacs and
Termux share a user id.

Toggle the row with `M-x extra-keys-mode`, or from **Options → Extra Keys
Row** in the menu bar when no keyboard is attached. A key such as
`(keymap-global-set "C-c k" #'extra-keys-mode)` is handy with an external
keyboard.

## Customizing

- `extra-keys-buttons`: the buttons, as `(LABEL . ACTION)` pairs. ACTION is a
  key vector to send (`[?\e]`, `[left]`, `[?\C-g]`, ...) or one of the modifier
  symbols `control`, `meta`, `shift`, `super`, `hyper`, `alt`.
- `extra-keys-arrow-labels`: arrow glyphs and their ASCII fallbacks
  (`<` `v` `^` `>`), used when no font can show the glyphs.
- `extra-keys-arrow-fonts`: fonts to try for the arrows. Android's default
  monospace font (Droid Sans Mono) has no arrows and Emacs does not fall back
  to another font for them on its own, so the first installed font in this list
  is added to the default fontset for the Arrows block.

The mode replaces `tab-bar-format` while it is on, so the tab bar shows the
keys instead of tabs, and restores it when turned off.

## Why the tab bar, not the tool bar

Emacs 30 added `modifier-bar-mode`, which puts modifier buttons in the tool
bar. On a Pixel 8 Pro (Android 17, Emacs 31.1), touches and mouse clicks on tool
bar buttons only highlighted them and never pressed them, while the tab bar
took clicks normally.

## How it works

Tab bar buttons run on the mouse or touch *press*. A modifier button then reads
the next event, skipping the release of its own click, motion and help-echo
events, and the bare `tab-bar` prefix symbol that `read-event` returns before a
tab bar click. If the next event is another press (a second modifier), it is
replayed and the pending modifiers carry over; otherwise the modifiers are
applied to it with `event-apply-modifier` and it is fed back as input.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
