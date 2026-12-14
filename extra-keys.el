;;; extra-keys.el --- Termux-style extra keys row in the tab bar  -*- lexical-binding: t -*-

;; Copyright (C) 2026 Joseph Corneli

;; Author: Joseph Corneli
;; Version: 0.1.0
;; Package-Requires: ((emacs "28.1"))
;; Keywords: convenience, android, touchscreen
;; URL: https://github.com/holtzermann17/emacs-extra-keys
;; SPDX-License-Identifier: GPL-3.0-or-later

;; This file is not part of GNU Emacs.

;;; Commentary:

;; A row of buttons at the top of the frame, like the "extra keys" row in
;; the Termux terminal app: ESC, TAB, the four arrows, and sticky
;; modifiers (Ctrl, Meta, Shift, Super, Hyper).
;;
;; A modifier button applies to the next key typed: click Shift and let
;; go, then type x, and you get X; click Ctrl then x and you get C-x.
;; Click several modifiers in turn to combine them.  A pending modifier
;; is shown highlighted until it is used.
;;
;; It is meant for Emacs on Android with the on-screen keyboard, where
;; Ctrl and Meta are otherwise out of reach, but it works on any graphical
;; Emacs with a tab bar.
;;
;; Why the tab bar and not the tool bar: Emacs 30 has `modifier-bar-mode',
;; which puts modifier buttons in the tool bar.  On a Pixel 8 Pro (Android
;; 17, Emacs 31.1) taps and mouse clicks on tool bar buttons only
;; highlighted them and never pressed them, while the tab bar takes clicks
;; normally.
;;
;; Usage:
;;
;;   (require 'extra-keys)
;;   (extra-keys-mode 1)
;;
;; Toggle with M-x extra-keys-mode, or from the Options menu.  The mode
;; replaces `tab-bar-format' while on, and restores it when turned off.

;;; Code:

(require 'seq)
(require 'tab-bar)

(defgroup extra-keys nil
  "A Termux-style extra keys row in the tab bar."
  :group 'convenience
  :prefix "extra-keys-")

(defcustom extra-keys-buttons
  '(("ESC" . [?\e])
    ("TAB" . [?\t])
    (left . [left])
    (down . [down])
    (up . [up])
    (right . [right])
    ("Ctrl" . control)
    ("Meta" . meta)
    ("Shift" . shift)
    ("Super" . super)
    ("Hyper" . hyper))
  "Buttons in the extra keys row, as (LABEL . ACTION) pairs.
LABEL is a string, or one of the symbols `left', `down', `up' or
`right', which are shown as arrows when the frame's font can display
them (see `extra-keys-arrow-labels').  ACTION is either a key vector
to send, or one of the modifier symbols `control', `meta', `shift',
`super', `hyper' or `alt', which applies to the next key typed."
  :type '(repeat (cons (choice string symbol)
                       (choice (vector :tag "Keys" (repeat sexp))
                               (symbol :tag "Modifier")))))

(defcustom extra-keys-arrow-labels
  '((left "←" "<")
    (down "↓" "v")
    (up "↑" "^")
    (right "→" ">"))
  "Labels for the arrow buttons: (NAME GLYPH FALLBACK).
GLYPH is used when the frame can display it, FALLBACK otherwise."
  :type '(repeat (list symbol string string)))

(defcustom extra-keys-arrow-fonts
  '("Noto Serif" "Source Sans Pro" "Roboto Flex" "DejaVu Sans" "Noto Sans Math")
  "Fonts to try for the arrow glyphs when the default font lacks them.
The first one installed is added to the default fontset for the
Arrows block (U+2190 to U+21FF).  On Android the default monospace
font (Droid Sans Mono) has no arrows, and Emacs does not fall back
to another font for them on its own."
  :type '(repeat string))

(defvar extra-keys--pending nil
  "Modifiers clicked so far, applied to the next key read.")

(defvar extra-keys--saved-tab-bar-format nil
  "`tab-bar-format' before `extra-keys-mode' replaced it.")

(defconst extra-keys--modifier-bits
  '((alt 22 "A-") (super 23 "s-") (hyper 24 "H-")
    (shift 25 "S-") (control 26 "C-") (meta 27 "M-"))
  "Arguments to `event-apply-modifier' for each modifier.")

(defconst extra-keys--area-prefixes
  '(tab-bar tool-bar menu-bar mode-line header-line tab-line)
  "Prefix symbols that `read-event' may return before a mouse event.")

(defun extra-keys--apply-modifiers (event modifiers)
  "Return EVENT with MODIFIERS applied."
  (dolist (m modifiers event)
    (let ((bits (cdr (assq m extra-keys--modifier-bits))))
      (setq event (event-apply-modifier event m (car bits) (cadr bits))))))

(defun extra-keys--push-keys (keys)
  "Make the events in vector KEYS the next input Emacs reads."
  (setq unread-command-events
        (append (mapcar (lambda (k) (cons t k)) keys)
                unread-command-events)))

(defun extra-keys--skip-p (event)
  "Return non-nil if EVENT is part of the click that ran a button.
Buttons run on the mouse or touch press.  The release, motion and
help-echo events after it, and the bare area prefix symbol that
`read-event' returns before a click on the tab bar, are not the key
the user means a modifier to apply to."
  (or (memq event extra-keys--area-prefixes)
      (and (consp event)
           (not (memq 'down (event-modifiers event)))
           (not (eq (car event) 'touchscreen-begin)))))

(defun extra-keys--modifier-command (modifier)
  "Return a command that applies MODIFIER to the next key read."
  (lambda ()
    (interactive)
    (push modifier extra-keys--pending)
    (when (fboundp 'frame-toggle-on-screen-keyboard)
      (frame-toggle-on-screen-keyboard nil nil))
    (force-mode-line-update t)
    (redisplay)
    (let ((prompt (concat (mapconcat
                           (lambda (m) (nth 2 (assq m extra-keys--modifier-bits)))
                           extra-keys--pending "")))
          event)
      (while (extra-keys--skip-p (setq event (read-event prompt))))
      (if (consp event)
          ;; A new press, perhaps another modifier button: replay it and
          ;; keep the pending modifiers for the key that follows.
          (push event unread-command-events)
        (let ((mods extra-keys--pending))
          (setq extra-keys--pending nil)
          (force-mode-line-update t)
          (extra-keys--push-keys
           (vector (extra-keys--apply-modifiers event mods))))))))

(defun extra-keys--key-command (keys)
  "Return a command that sends KEYS."
  (lambda () (interactive) (extra-keys--push-keys keys)))

(defun extra-keys--label (label)
  "Return the display string for LABEL."
  (if (stringp label)
      label
    (let ((entry (cdr (assq label extra-keys-arrow-labels))))
      (cond ((null entry) (symbol-name label))
            ((char-displayable-p (string-to-char (car entry))) (car entry))
            (t (cadr entry))))))

(defun extra-keys--format ()
  "Tab bar items for `extra-keys-buttons'."
  (let ((i 0))
    (mapcar
     (lambda (button)
       (setq i (1+ i))
       (let* ((action (cdr button))
              (modifier-p (symbolp action))
              (on (and modifier-p (memq action extra-keys--pending))))
         `(,(intern (format "extra-keys-%d" i))
           menu-item
           ,(propertize (format " %s " (extra-keys--label (car button)))
                        'face (if on 'tab-bar-tab 'tab-bar-tab-inactive))
           ,(if modifier-p
                (extra-keys--modifier-command action)
              (extra-keys--key-command action))
           :help ,(if modifier-p
                      (format "Apply %s to the next key" action)
                    (format "Send %s" (key-description action))))))
     extra-keys-buttons)))

(defun extra-keys--setup-arrow-font ()
  "Add a font with arrow glyphs to the default fontset if needed."
  (unless (char-displayable-p ?←)
    (let ((family (seq-find (lambda (f) (member f (font-family-list)))
                            extra-keys-arrow-fonts)))
      (when family
        (set-fontset-font t '(#x2190 . #x21FF) (font-spec :family family)
                          nil 'prepend)))))

;;;###autoload
(define-minor-mode extra-keys-mode
  "Show a Termux-style extra keys row in the tab bar.
ESC, TAB and arrow buttons send their key; modifier buttons apply
to the next key typed."
  :global t
  :group 'extra-keys
  (if extra-keys-mode
      (progn
        (unless extra-keys--saved-tab-bar-format
          (setq extra-keys--saved-tab-bar-format tab-bar-format))
        (when (display-graphic-p)
          (extra-keys--setup-arrow-font))
        (setq tab-bar-format '(extra-keys--format))
        (tab-bar-mode 1))
    (setq extra-keys--pending nil)
    (when extra-keys--saved-tab-bar-format
      (setq tab-bar-format extra-keys--saved-tab-bar-format
            extra-keys--saved-tab-bar-format nil))
    (tab-bar-mode -1)))

(with-eval-after-load 'menu-bar
  (define-key-after (lookup-key global-map [menu-bar options])
    [extra-keys-mode]
    '(menu-item "Extra Keys Row" extra-keys-mode
                :button (:toggle . extra-keys-mode))))

(provide 'extra-keys)
;;; extra-keys.el ends here
