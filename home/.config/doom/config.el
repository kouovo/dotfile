;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")

;; Doom exposes five (optional) variables for controlling fonts in Doom:
;;
;; - `doom-font' -- the primary font to use
;; - `doom-variable-pitch-font' -- a non-monospace font (where applicable)
;; - `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;; - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
;; Specify both a dark and light theme, like so and Doom will choose which one
;; to load based on your system light/dark setting:
;;
;;   (setq doom-theme '(doom-one   . doom-one-light))   ; (DARK . LIGHT)
;;
;; If you want more pro-active theme switching based on OS light/dark mode, look
;; up the `auto-dark' package.

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type 'relative)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!
(setq org-directory "~/org/")


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `with-eval-after-load' block, otherwise Doom's defaults may override your
;; settings. E.g.
;;
;;   (with-eval-after-load 'PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look them up).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.


(setq doom-font (font-spec :family "Iosevka Nerd Font Mono" :size 22 :weight 'regular))

(defun my/set-cjk-font ()
  ;; 用 t（全局默认 fontset），daemon 启动时没有 GUI frame，
  ;; (frame-parameter nil 'font) 拿到的是终端 frame 的 fontset，GUI frame 用不上
  (let ((maple (font-spec :family "Maple Mono NF CN")))
    (dolist (charset '(kana han symbol cjk-misc bopomofo))
      (set-fontset-font t charset maple))
    ;; Nerd Font 图标（PUA），覆盖 Doom 默认的 Symbols Nerd Font Mono
    (dolist (range '((#xe000 . #xf8ff) (#xf0000 . #xfffff)))
      (set-fontset-font t range maple))))

(add-hook 'after-setting-font-hook #'my/set-cjk-font)

(setq +emacs-lisp-enable-extra-fontification nil)

(defun +koda/set (variant)
  (interactive (list (intern (completing-read "koda: " '("dark" "light") nil t))))
  (let ((theme (if (eq variant 'dark) 'koda-dark 'koda-light)))
    (unless (equal custom-enabled-themes (list theme))
      (mapc #'disable-theme custom-enabled-themes)
      (setq doom-theme theme)
      (load-theme theme t))))

(defun +koda/sync-darkman ()
  (interactive)
  (+koda/set (if (equal (string-trim (shell-command-to-string "darkman get 2>/dev/null")) "dark")
                 'dark 'light)))

(setq doom-theme
      (if (equal (string-trim (shell-command-to-string "darkman get 2>/dev/null")) "dark")
          'koda-dark 'koda-light))

(use-package! nano-modeline
  :demand t
  :config
  (setq-default mode-line-format nil)
  (add-hook 'emacs-startup-hook (lambda () (setq-default mode-line-format nil)) 90)
  (nano-modeline-text-mode t)
  (add-hook 'prog-mode-hook            #'nano-modeline-prog-mode)
  (add-hook 'text-mode-hook            #'nano-modeline-text-mode)
  (add-hook 'org-mode-hook             #'nano-modeline-org-mode)
  (add-hook 'term-mode-hook            #'nano-modeline-term-mode)
  (add-hook 'messages-buffer-mode-hook #'nano-modeline-message-mode)
  (add-hook 'org-capture-mode-hook     #'nano-modeline-org-capture-mode)
  (add-hook 'org-agenda-mode-hook      #'nano-modeline-org-agenda-mode)

  (defun +nano/refresh-modeline (&rest _)
    (let* ((frame (or (seq-find #'display-graphic-p (frame-list)) (selected-frame)))
           (fg (face-foreground 'default frame t))
           (bg (face-background 'default frame t))
           (hl (face-background 'header-line frame t))
           (shadow (face-foreground 'shadow frame t)))
      (when (and (stringp bg) (string-prefix-p "#" bg))
        (set-face-attribute 'nano-modeline-active nil
                            :foreground fg :background hl
                            :box `(:line-width 1 :color ,bg))
        (set-face-attribute 'nano-modeline-status nil :foreground bg :background shadow)
        (set-face-attribute 'nano-modeline--empty-face nil :foreground fg)
        (force-mode-line-update t))))
  (add-hook 'enable-theme-functions #'+nano/refresh-modeline)
  (add-hook 'server-after-make-frame-hook #'+nano/refresh-modeline)
  (add-hook 'window-setup-hook #'+nano/refresh-modeline))

(dolist (p '((internal-border-width . 24)
             (left-fringe . 6)
             (right-fringe . 0)
             (vertical-scroll-bars . nil)))
  (add-to-list 'default-frame-alist p))

(add-hook! 'doom-init-ui-hook
  (setq window-divider-default-right-width 24
        window-divider-default-bottom-width 0
        window-divider-default-places 'right-only)
  (window-divider-mode -1)
  (window-divider-mode 1)
  (set-display-table-slot standard-display-table 'truncation (make-glyph-code ?… 'shadow))
  (set-display-table-slot standard-display-table 'wrap (make-glyph-code ?- 'shadow)))

(add-hook! 'doom-first-buffer-hook
  (require 'server)
  (unless (or (daemonp) (server-running-p))
    (server-start)))

(load! "+options")
(load! "+keymaps")
(load! "+navigation")
(load! "+editing")
(load! "+lsp")
(load! "+agent")
