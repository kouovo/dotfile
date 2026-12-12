;;; $DOOMDIR/+keymaps.el -*- lexical-binding: t; -*-

(after! evil
  (evil-define-motion +evil/next-line-or-visual (count)
    :type line
    (if count
        (evil-next-line count)
      (evil-next-visual-line 1)))

  (evil-define-motion +evil/previous-line-or-visual (count)
    :type line
    (if count
        (evil-previous-line count)
      (evil-previous-visual-line 1)))

  (defun +evil/search-next-forward (count)
    (interactive "p")
    (if (eq evil-search-module 'evil-search)
        (if (eq evil-ex-search-direction 'forward)
            (evil-ex-search-next count)
          (evil-ex-search-previous count))
      (if evil-search-forward
          (evil-search-next count)
        (evil-search-previous count)))
    (when (evil-normal-state-p)
      (ignore-errors (evil-open-fold-rec))))

  (defun +evil/search-prev-backward (count)
    (interactive "p")
    (if (eq evil-search-module 'evil-search)
        (if (eq evil-ex-search-direction 'forward)
            (evil-ex-search-previous count)
          (evil-ex-search-next count))
      (if evil-search-forward
          (evil-search-previous count)
        (evil-search-next count)))
    (when (evil-normal-state-p)
      (ignore-errors (evil-open-fold-rec)))))

(defun +window/toggle-zoom ()
  (interactive)
  (let ((saved (frame-parameter nil '+window-zoom-wconf))
        (win (frame-parameter nil '+window-zoom-win)))
    (if (and saved (eq win (selected-window)))
        (progn
          (set-frame-parameter nil '+window-zoom-wconf nil)
          (set-frame-parameter nil '+window-zoom-win nil)
          (if (window-configuration-p saved)
              (set-window-configuration saved)
            (balance-windows)))
      (set-frame-parameter nil '+window-zoom-wconf (current-window-configuration))
      (set-frame-parameter nil '+window-zoom-win (selected-window))
      (doom/window-enlargen))))

(defun +evil/save-and-normal ()
  (interactive)
  (when (or (buffer-file-name) (buffer-modified-p))
    (save-buffer))
  (when (and (bound-and-true-p evil-local-mode)
             (not (evil-normal-state-p)))
    (evil-normal-state)))

(defun +evil/select-all ()
  (interactive)
  (goto-char (point-min))
  (evil-visual-line)
  (goto-char (point-max)))

(defun +diag--flycheck-jump (dir &optional level)
  (let* ((errs (seq-filter (lambda (e)
                             (or (null level)
                                 (eq (flycheck-error-level e) level)))
                           flycheck-current-errors))
         (pos (point))
         (target (if (> dir 0)
                     (seq-find (lambda (e) (> (flycheck-error-pos e) pos)) errs)
                   (car (last (seq-filter (lambda (e) (< (flycheck-error-pos e) pos)) errs))))))
    (if target
        (goto-char (flycheck-error-pos target))
      (message "No %s %s" (if (> dir 0) "next" "previous") (or level "diagnostic")))))

(defun +diag/next ()
  (interactive)
  (cond ((bound-and-true-p flymake-mode) (flymake-goto-next-error nil nil t))
        ((bound-and-true-p flycheck-mode) (flycheck-next-error))
        (t (next-error))))

(defun +diag/prev ()
  (interactive)
  (cond ((bound-and-true-p flymake-mode) (flymake-goto-prev-error nil nil t))
        ((bound-and-true-p flycheck-mode) (flycheck-previous-error))
        (t (previous-error))))

(defun +diag/next-error ()
  (interactive)
  (cond ((bound-and-true-p flymake-mode) (flymake-goto-next-error nil '(:error) t))
        ((bound-and-true-p flycheck-mode) (+diag--flycheck-jump 1 'error))
        (t (next-error))))

(defun +diag/prev-error ()
  (interactive)
  (cond ((bound-and-true-p flymake-mode) (flymake-goto-prev-error nil '(:error) t))
        ((bound-and-true-p flycheck-mode) (+diag--flycheck-jump -1 'error))
        (t (previous-error))))

(defun +diag/next-warning ()
  (interactive)
  (cond ((bound-and-true-p flymake-mode) (flymake-goto-next-error nil '(:warning) t))
        ((bound-and-true-p flycheck-mode) (+diag--flycheck-jump 1 'warning))
        (t (next-error))))

(defun +diag/prev-warning ()
  (interactive)
  (cond ((bound-and-true-p flymake-mode) (flymake-goto-prev-error nil '(:warning) t))
        ((bound-and-true-p flycheck-mode) (+diag--flycheck-jump -1 'warning))
        (t (previous-error))))

(defun +diag/show-at-point ()
  (interactive)
  (cond ((bound-and-true-p flymake-mode)
         (let ((diags (flymake-diagnostics (point))))
           (if diags
               (message "%s" (mapconcat #'flymake-diagnostic-text diags "\n"))
             (message "No diagnostics at point"))))
        ((bound-and-true-p flycheck-mode)
         (if (fboundp 'flycheck-popup-tip-show-popup)
             (flycheck-popup-tip-show-popup)
           (flycheck-display-error-at-point)))
        (t (message "No syntax checker active"))))

(defun +keys--separate-c-m (&optional frame)
  (with-selected-frame (or frame (selected-frame))
    (when (display-graphic-p)
      (define-key input-decode-map [?\C-m] [C-m]))))
(add-hook 'after-make-frame-functions #'+keys--separate-c-m)
(add-hook 'doom-init-ui-hook #'+keys--separate-c-m)
(mapc #'+keys--separate-c-m (frame-list))
(define-key function-key-map [C-m] (kbd "RET"))

(map!
 :nv "j" #'+evil/next-line-or-visual
 :nv "k" #'+evil/previous-line-or-visual

 :nm "C-h" #'evil-window-left
 :nm "C-j" #'evil-window-down
 :nm "C-k" #'evil-window-up
 :nm "C-l" #'evil-window-right

 :n "H" #'previous-buffer
 :n "L" #'next-buffer

 :nvo "n" #'+evil/search-next-forward
 :nvo "N" #'+evil/search-prev-backward

 :niv "C-s" #'+evil/save-and-normal

 :n "C-a" #'+evil/select-all

 :nm [C-m] #'evil-jump-forward

 :n "[q" #'previous-error
 :n "]q" #'next-error

 :n "]d" #'+diag/next
 :n "[d" #'+diag/prev
 :n "]e" #'+diag/next-error
 :n "[e" #'+diag/prev-error
 :n "]w" #'+diag/next-warning
 :n "[w" #'+diag/prev-warning

 (:when (modulep! :ui vc-gutter)
  :n "]c" #'+vc-gutter/next-hunk
  :n "[c" #'+vc-gutter/previous-hunk))

(map! :map evil-window-map
      :desc "Close window"       "q" #'evil-window-delete
      :desc "Close other windows" "o" #'doom/window-maximize-buffer
      :desc "Zoom/Unzoom window" "z" #'+window/toggle-zoom)

(map! :leader
      (:prefix "b"
       :desc "Switch to last buffer" "b" #'evil-switch-to-windows-last-buffer
       :desc "Kill other buffers"    "o" #'doom/kill-other-buffers
       :desc "Kill all buffers"      "a" #'doom/kill-all-buffers)
      (:prefix "c"
       :desc "Line diagnostics"      "d" #'+diag/show-at-point))

(after! corfu
  (map! :map corfu-map
        :gi "TAB"     #'corfu-insert
        :gi [tab]     #'corfu-insert
        "S-TAB"       #'corfu-previous
        [backtab]     #'corfu-previous
        "C-n"         #'corfu-next
        "C-p"         #'corfu-previous
        "C-j"         nil
        "C-k"         nil))

(after! yasnippet
  (map! :map yas-keymap
        "C-j" #'yas-next-field-or-maybe-expand
        "C-k" #'yas-prev-field))

;; ghostel speaks the Kitty keyboard protocol, so S-RET / M-RET reach agent
;; CLIs natively (newline / queue follow-up); no custom senders needed.

(defun +ghostel/copy-mode-exit ()
  "Leave copy/emacs mode and resume typing in the terminal."
  (interactive)
  (ghostel-readonly-exit)
  (when (bound-and-true-p evil-local-mode) (evil-insert-state)))

(after! ghostel
  (map! :map ghostel-readonly-mode-map
        :nv "q" #'+ghostel/copy-mode-exit))

;; evil-ghostel passes C-k / C-l etc. through to the terminal in insert
;; state; its minor-mode map beats the major-mode map, so bind here.
(after! evil-ghostel
  (map! :map evil-ghostel-mode-map
        :niv "C-h"   #'evil-window-left
        :niv "C-j"   #'evil-window-down
        :niv "C-k"   #'evil-window-up
        :niv "C-l"   #'evil-window-right))
