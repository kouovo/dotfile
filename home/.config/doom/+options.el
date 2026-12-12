;;; $DOOMDIR/+options.el -*- lexical-binding: t; -*-

(setq scroll-margin 4
      hscroll-margin 8
      scroll-conservatively 101
      hscroll-step 1)

(dolist (hook '(term-mode-hook
                ghostel-mode-hook
                eshell-mode-hook
                comint-mode-hook))
  (add-hook hook (lambda () (setq-local scroll-margin 0))))

;; Read subprocess output right away instead of waiting for larger chunks.
;; This makes streaming TUIs (agents, builds) less choppy.
(setq process-adaptive-read-buffering nil)

(add-hook! 'ghostel-mode-hook
  (setq-local cursor-in-non-selected-windows nil ; skip drawing an extra cursor in the unfocused side window
              truncate-lines t                   ; the terminal handles wrapping itself
              word-wrap nil
              bidi-paragraph-direction 'left-to-right))

(setq-default truncate-lines t
              word-wrap t)
(add-hook 'markdown-mode-hook #'visual-line-mode)
(add-hook 'org-mode-hook #'visual-line-mode)

(setq-default tab-width 2
              indent-tabs-mode nil)

(setq evil-split-window-below t
      evil-vsplit-window-right t
      window-combination-resize t)

(setq create-lockfiles nil
      make-backup-files nil)

(setq case-fold-search t
      evil-ex-search-case 'smart)

(setq +default-want-RET-continue-comments nil
      +evil-want-o/O-to-continue-comments nil
      +electric-continue-comments nil)

(setq which-key-idle-delay 0.3)

(after! corfu
  (setq corfu-count 14
        corfu-preselect 'valid
        corfu-auto-delay 0.15
        corfu-auto-prefix 1))
