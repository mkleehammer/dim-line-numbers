;;; dim-line-numbers-test.el --- Tests for dim-line-numbers  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Michael Kleehammer

;; SPDX-License-Identifier: MIT

;;; Commentary:

;; Run with:
;;
;;   emacs --batch -Q -L . -l dim-line-numbers-test.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'dim-line-numbers)


(defmacro dim-line-numbers-test--with-windows (&rest body)
  "Run BODY with two windows and the mode off before and after.
Inside BODY, `w1' is the selected window and `w2' the other one."
  (declare (indent 0))
  `(save-window-excursion
     (delete-other-windows)
     (let* ((w1 (selected-window))
            (w2 (split-window)))
       (ignore w1 w2)
       (unwind-protect
           (progn ,@body)
         (dim-line-numbers-mode -1)))))


(defun dim-line-numbers-test--dim-p (window)
  "Return the dim parameter of WINDOW."
  (window-parameter window 'dim-line-numbers--dim))


(defun dim-line-numbers-test--our-remaps (buffer)
  "Return the faces in BUFFER that have this package's remaps."
  (with-current-buffer buffer
    (cl-loop for (face . specs) in face-remapping-alist
             when (cl-some (lambda (spec)
                             (and (eq (car-safe spec) :filtered)
                                  (equal (nth 1 spec)
                                         '(:window dim-line-numbers--dim t))))
                           specs)
             collect face)))


(ert-deftest dim-line-numbers-test-dims-only-unselected ()
  "Only the selected window keeps its normal line numbers."
  (dim-line-numbers-test--with-windows
    (dim-line-numbers-mode 1)
    (should-not (dim-line-numbers-test--dim-p w1))
    (should (dim-line-numbers-test--dim-p w2))
    (select-window w2)
    (dim-line-numbers--update)
    (should (dim-line-numbers-test--dim-p w1))
    (should-not (dim-line-numbers-test--dim-p w2))))


(ert-deftest dim-line-numbers-test-same-buffer-two-windows ()
  "A buffer shown in two windows dims only in the unselected one."
  (dim-line-numbers-test--with-windows
    (set-window-buffer w2 (window-buffer w1))
    (dim-line-numbers-mode 1)
    (should-not (dim-line-numbers-test--dim-p w1))
    (should (dim-line-numbers-test--dim-p w2))))


(ert-deftest dim-line-numbers-test-remaps-all-faces ()
  "Every line-number face is remapped, once, in displayed buffers."
  (dim-line-numbers-test--with-windows
    (dim-line-numbers-mode 1)
    (dim-line-numbers-mode 1)
    (dim-line-numbers--update)
    (should (equal (sort (dim-line-numbers-test--our-remaps (window-buffer w1))
                         #'string<)
                   (sort (mapcar #'car dim-line-numbers--faces) #'string<)))))


(ert-deftest dim-line-numbers-test-coexists-with-text-scale ()
  "Buffers with their own face remaps, such as from text scaling, still dim."
  (dim-line-numbers-test--with-windows
    (let ((buffer (generate-new-buffer "dln-scaled")))
      (unwind-protect
          (progn
            (with-current-buffer buffer (text-scale-increase 1))
            (set-window-buffer w2 buffer)
            (dim-line-numbers-mode 1)
            (with-current-buffer buffer (text-scale-increase 1))
            (should (memq 'line-number (dim-line-numbers-test--our-remaps buffer)))
            (should (assq 'default (buffer-local-value 'face-remapping-alist
                                                       buffer))))
        (kill-buffer buffer)))))


(ert-deftest dim-line-numbers-test-major-mode-change ()
  "A major mode change in a displayed buffer restores the remaps."
  (dim-line-numbers-test--with-windows
    (let ((buffer (generate-new-buffer "dln-mode")))
      (unwind-protect
          (progn
            (set-window-buffer w2 buffer)
            (dim-line-numbers-mode 1)
            (with-current-buffer buffer (emacs-lisp-mode))
            (should (equal (length (dim-line-numbers-test--our-remaps buffer))
                           (length dim-line-numbers--faces))))
        (kill-buffer buffer)))))


(ert-deftest dim-line-numbers-test-undisplayed-buffer-untouched ()
  "Buffers not shown in a window get no remaps from a major mode change."
  (let ((buffer (generate-new-buffer " dln-hidden")))
    (unwind-protect
        (progn
          (dim-line-numbers-mode 1)
          (with-current-buffer buffer (emacs-lisp-mode))
          (should-not (dim-line-numbers-test--our-remaps buffer)))
      (dim-line-numbers-mode -1)
      (kill-buffer buffer))))


(ert-deftest dim-line-numbers-test-turn-off-cleans-up ()
  "Turning the mode off removes remaps, parameters and hooks, keeping others' remaps."
  (dim-line-numbers-test--with-windows
    (let ((buffer (window-buffer w1))
          cookie)
      (unwind-protect
          (progn
            (with-current-buffer buffer
              (setq cookie (face-remap-add-relative 'line-number 'bold)))
            (dim-line-numbers-mode 1)
            (dim-line-numbers-mode -1)
            (should-not (dim-line-numbers-test--our-remaps buffer))
            (should (assq 'line-number
                          (buffer-local-value 'face-remapping-alist buffer)))
            (should-not (dim-line-numbers-test--dim-p w1))
            (should-not (dim-line-numbers-test--dim-p w2))
            (should-not (memq #'dim-line-numbers--update
                              window-state-change-hook))
            (should-not (memq #'dim-line-numbers--after-major-mode
                              after-change-major-mode-hook)))
        (with-current-buffer buffer
          (face-remap-remove-relative cookie))))))


(ert-deftest dim-line-numbers-test-global-entry-untouched ()
  "A global remap of a line-number face is neither changed nor duplicated."
  (let* ((global-entry (list 'line-number-current-line 'bold
                             'line-number-current-line))
         (saved (default-value 'face-remapping-alist))
         (a (generate-new-buffer "dln-a"))
         (b (generate-new-buffer "dln-b")))
    (unwind-protect
        (dim-line-numbers-test--with-windows
          (setq-default face-remapping-alist (list global-entry))
          (set-window-buffer w1 a)
          (set-window-buffer w2 b)
          (dim-line-numbers-mode 1)
          (should (equal (default-value 'face-remapping-alist)
                         '((line-number-current-line
                            bold line-number-current-line))))
          (dolist (buffer (list a b))
            (should (equal (length (dim-line-numbers-test--our-remaps buffer))
                           (length dim-line-numbers--faces))))
          (dim-line-numbers-mode -1)
          (should (equal (default-value 'face-remapping-alist)
                         '((line-number-current-line
                            bold line-number-current-line)))))
      (setq-default face-remapping-alist saved)
      (kill-buffer a)
      (kill-buffer b))))


(ert-deftest dim-line-numbers-test-minibuffer-keeps-origin-bright ()
  "While the minibuffer is selected, the window it came from stays bright."
  (dim-line-numbers-test--with-windows
    (cl-letf (((symbol-function 'selected-window)
               (lambda () (minibuffer-window)))
              ((symbol-function 'minibuffer-selected-window)
               (lambda () w2)))
      (should (eq (dim-line-numbers--bright-window) w2)))))


(ert-deftest dim-line-numbers-test-minibuffer-without-origin ()
  "With no window to return to, the minibuffer window itself is bright."
  (dim-line-numbers-test--with-windows
    (cl-letf (((symbol-function 'selected-window)
               (lambda () (minibuffer-window)))
              ((symbol-function 'minibuffer-selected-window)
               (lambda () nil)))
      (should (eq (dim-line-numbers--bright-window) (minibuffer-window))))))


(provide 'dim-line-numbers-test)
;;; dim-line-numbers-test.el ends here
