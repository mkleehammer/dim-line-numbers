;;; dim-line-numbers.el --- Dim line numbers in inactive windows  -*- lexical-binding: t; -*-

;; Copyright (C) 2023-2026 Michael Kleehammer

;; Author: Michael Kleehammer <michael@kleehammer.com>
;; Assisted-by: Claude:claude-opus-5-5
;; Maintainer: Michael Kleehammer <michael@kleehammer.com>
;; URL: https://github.com/mkleehammer/dim-line-numbers
;; Version: 0.1.0
;; Package-Requires: ((emacs "27.1"))
;; Keywords: faces, convenience

;; SPDX-License-Identifier: MIT

;; This file is not part of GNU Emacs.

;; Permission is hereby granted, free of charge, to any person obtaining a copy
;; of this software and associated documentation files (the "Software"), to deal
;; in the Software without restriction, including without limitation the rights
;; to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
;; copies of the Software, and to permit persons to whom the Software is
;; furnished to do so, subject to the following conditions:
;;
;; The above copyright notice and this permission notice shall be included in all
;; copies or substantial portions of the Software.
;;
;; THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
;; IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
;; FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
;; AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
;; LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
;; OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
;; SOFTWARE.

;;; Commentary:

;; `dim-line-numbers-mode' is a global minor mode that draws the line numbers
;; of non-selected windows in dimmer faces, so the selected window stands out
;; while the text of every window stays fully readable.
;;
;; It works per window, not per buffer: when one buffer is shown in two
;; windows, only the selected one keeps its normal line numbers.  It changes
;; only the line numbers, unlike auto-dim-other-buffers and dimmer, which dim
;; every face in the other windows or buffers.
;;
;; In inactive windows, line numbers use `dim-line-numbers-inactive', and the
;; line holding the window's point uses `dim-line-numbers-inactive-current',
;; which is a little brighter so you can still see where point is.  While the
;; minibuffer is active, the window it was entered from keeps its normal line
;; numbers.
;;
;; To use it:
;;
;;   (dim-line-numbers-mode 1)
;;
;; On Emacs 31 and later, setting `global-hl-line-sticky-flag' to `window'
;; highlights the point line of non-selected windows too, which pairs well
;; with this mode.

;;; Code:

(require 'face-remap)


(defgroup dim-line-numbers nil
  "Dim line numbers in inactive windows."
  :group 'display-line-numbers
  :prefix "dim-line-numbers-")


(defface dim-line-numbers-inactive
  '((((class color) (min-colors 88) (background dark)) :foreground "#505050")
    (((class color) (min-colors 88) (background light)) :foreground "#c0c0c0")
    (t :inherit shadow))
  "Face for line numbers in inactive windows."
  :group 'dim-line-numbers)


(defface dim-line-numbers-inactive-current
  '((((class color) (min-colors 88) (background dark)) :foreground "#707070")
    (((class color) (min-colors 88) (background light)) :foreground "#a0a0a0")
    (t :inherit shadow))
  "Face for the line number of point's line in inactive windows."
  :group 'dim-line-numbers)


(defconst dim-line-numbers--faces
  '((line-number . dim-line-numbers-inactive)
    (line-number-current-line . dim-line-numbers-inactive-current)
    (line-number-major-tick . dim-line-numbers-inactive)
    (line-number-minor-tick . dim-line-numbers-inactive))
  "Alist mapping each line-number face to the face used in inactive windows.")


(defvar-local dim-line-numbers--cookies nil
  "Cookies from `face-remap-add-relative' for this buffer's remaps.
Changing the major mode resets this along with `face-remapping-alist'.")


(defun dim-line-numbers--unshare-entries ()
  "Copy entries for the line-number faces that are shared with the global value.
`face-remap-add-relative' modifies a face's entry in place, and
making `face-remapping-alist' buffer-local copies only the list
itself, so an entry from the global value would carry this
buffer's remaps into every buffer."
  (make-local-variable 'face-remapping-alist)
  (let ((global (default-value 'face-remapping-alist)))
    (setq face-remapping-alist
          (mapcar (lambda (entry)
                    (if (and (assq (car-safe entry) dim-line-numbers--faces)
                             (memq entry global))
                        (copy-sequence entry)
                      entry))
                  face-remapping-alist))))


(defun dim-line-numbers--add-remaps ()
  "Remap the line-number faces of the current buffer for inactive windows.
Each remap applies only in windows whose `dim-line-numbers--dim'
parameter is t.  Following each dimmed face with `line-number' and
`default' fully specifies the face, so attributes set only on the
current-line and tick faces, such as a background or bold weight,
don't show in inactive windows."
  (unless dim-line-numbers--cookies
    (dim-line-numbers--unshare-entries)
    (setq dim-line-numbers--cookies
          (mapcar (lambda (pair)
                    (face-remap-add-relative
                     (car pair)
                     `(:filtered (:window dim-line-numbers--dim t)
                                 (,(cdr pair) line-number default))))
                  dim-line-numbers--faces))))


(defun dim-line-numbers--remove-remaps ()
  "Remove this package's face remaps from the current buffer."
  (mapc #'face-remap-remove-relative dim-line-numbers--cookies)
  (setq dim-line-numbers--cookies nil))


(defun dim-line-numbers--after-major-mode ()
  "Restore the remaps after a major mode change in a displayed buffer.
Buffers not shown in any window get their remaps when they are
displayed, which keeps temporary buffers free of them."
  (when (get-buffer-window (current-buffer) t)
    (dim-line-numbers--add-remaps)))


(defun dim-line-numbers--bright-window ()
  "Return the window whose line numbers are not dimmed.
This is the selected window, except while the minibuffer is
selected, when it is the window the minibuffer was entered from."
  (let ((window (selected-window)))
    (or (and (window-minibuffer-p window)
             (minibuffer-selected-window))
        window)))


(defun dim-line-numbers--update ()
  "Mark every window except the bright one as dim.
Also make sure each displayed buffer has the face remaps."
  (let ((bright (dim-line-numbers--bright-window)))
    (walk-windows
     (lambda (window)
       (with-current-buffer (window-buffer window)
         (dim-line-numbers--add-remaps))
       (let ((dim (not (eq window bright))))
         (unless (eq dim (window-parameter window 'dim-line-numbers--dim))
           (set-window-parameter window 'dim-line-numbers--dim dim)
           (force-window-update window))))
     'nomini t)))


(defun dim-line-numbers--turn-on ()
  "Install the hooks and dim the inactive windows."
  (add-hook 'window-state-change-hook #'dim-line-numbers--update)
  (add-hook 'after-change-major-mode-hook #'dim-line-numbers--after-major-mode)
  (dim-line-numbers--update))


(defun dim-line-numbers--turn-off ()
  "Remove the hooks, remaps and window parameters."
  (remove-hook 'window-state-change-hook #'dim-line-numbers--update)
  (remove-hook 'after-change-major-mode-hook
               #'dim-line-numbers--after-major-mode)
  (dolist (buffer (buffer-list))
    (with-current-buffer buffer
      (when dim-line-numbers--cookies
        (dim-line-numbers--remove-remaps))))
  (walk-windows
   (lambda (window)
     (when (window-parameter window 'dim-line-numbers--dim)
       (set-window-parameter window 'dim-line-numbers--dim nil)
       (force-window-update window)))
   'nomini t))


;;;###autoload
(define-minor-mode dim-line-numbers-mode
  "Toggle dimming of line numbers in inactive windows.

When enabled, line numbers in every window except the selected
one use `dim-line-numbers-inactive', and the line number of
point's line uses `dim-line-numbers-inactive-current'.  While the
minibuffer is selected, the window it was entered from keeps its
normal line numbers."
  :global t
  :group 'dim-line-numbers
  (if dim-line-numbers-mode
      (dim-line-numbers--turn-on)
    (dim-line-numbers--turn-off)))


(provide 'dim-line-numbers)
;;; dim-line-numbers.el ends here
