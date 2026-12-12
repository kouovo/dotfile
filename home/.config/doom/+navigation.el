;;; $DOOMDIR/+navigation.el -*- lexical-binding: t; -*-

(after! consult
  (unless (string-match-p "--hidden" consult-ripgrep-args)
    (setq consult-ripgrep-args
          (concat consult-ripgrep-args " --hidden --glob=!.git")))
  (when (boundp 'consult-fd-args)
    (setq consult-fd-args
          (if (listp consult-fd-args)
              (append consult-fd-args '("--hidden" "--exclude" ".git"))
            (concat consult-fd-args " --hidden --exclude .git")))))

(defun +search/find-files ()
  (interactive)
  (if (doom-project-p)
      (projectile-find-file)
    (if (fboundp 'consult-fd)
        (consult-fd default-directory)
      (call-interactively #'find-file))))

(defun +search/ripgrep-for-replace (&optional dir)
  (interactive "P")
  (let* ((initial (when (use-region-p)
                    (prog1 (buffer-substring-no-properties (region-beginning) (region-end))
                      (deactivate-mark))))
         (target (if dir default-directory (or (doom-project-root) default-directory))))
    (consult-ripgrep target initial)))

(defun +diag/list-project ()
  (interactive)
  (cond ((bound-and-true-p flymake-mode) (consult-flymake t))
        ((bound-and-true-p flycheck-mode) (consult-flycheck))
        (t (message "No syntax checker active"))))

(defun +diag/list-buffer ()
  (interactive)
  (cond ((bound-and-true-p flymake-mode) (consult-flymake))
        ((bound-and-true-p flycheck-mode) (consult-flycheck))
        (t (message "No syntax checker active"))))

(defun +search/workspace-symbols ()
  (interactive)
  (if (and (bound-and-true-p eglot--managed-mode)
           (fboundp 'consult-eglot-symbols))
      (call-interactively #'consult-eglot-symbols)
    (call-interactively #'consult-imenu-multi)))

(after! wgrep
  (setq wgrep-auto-save-buffer t)
  (map! :map wgrep-mode-map
        :niv "C-s" #'wgrep-finish-edit))

(remove-hook 'doom-first-input-hook #'evil-snipe-mode)
(after! evil-snipe
  (evil-snipe-mode -1))

(after! avy
  (setq avy-all-windows t
        avy-background t
        avy-timeout-seconds 0.3))

(map! :nvo "s" #'evil-avy-goto-char-timer
      :no  "S" #'evil-avy-goto-line)

(add-hook 'dired-mode-hook #'dired-hide-details-mode)

(after! dirvish
  (setq dirvish-use-header-line 'global
        dirvish-use-mode-line nil
        dirvish-mode-line-bar-image-width 0
        dirvish-header-line-height 24
        dirvish-header-line-format '(:left (path) :right (vc-info omit sort index))
        dirvish-attributes '(vc-state subtree-state file-size)
        dirvish-default-layout '(1 0.14 0.55))
  (map! :map dirvish-mode-map
        :n "-"   #'dired-up-directory
        :n "h"   #'dired-up-directory
        :n "H"   #'dired-up-directory
        :n "l"   #'dired-find-file
        :n "L"   #'dired-find-file
        :n "C-s" #'wdired-change-to-wdired-mode
        :n "C-v" #'+dired/find-file-vsplit
        :n "gy"  #'+dired/yank-full-path
        :n "gX"  #'+dired/open-externally
        :n "g~"  #'+dired/set-cwd))

(after! dirvish-subtree
  (setopt dirvish-subtree-state-style 'arrow))

(defun +dired/yank-full-path ()
  (interactive)
  (if-let* ((path (dired-get-filename nil t)))
      (progn
        (kill-new path)
        (message "Yanked path: %s" path))
    (message "Cursor is not on a valid entry")))

(defun +dired/open-externally ()
  (interactive)
  (if-let* ((path (dired-get-filename nil t)))
      (let ((cmd (cond ((featurep :system 'macos) "open")
                       (t "xdg-open"))))
        (start-process "open-externally" nil cmd path)
        (message "Opening: %s" path))
    (message "Cursor is not on a valid entry")))

(defun +dired/set-cwd ()
  (interactive)
  (let ((dir (dired-current-directory)))
    (cd dir)
    (message "Changed directory to %s" dir)))

(defun +dired/find-file-vsplit ()
  (interactive)
  (when-let* ((file (dired-get-file-for-visit)))
    (let ((win (split-window-right)))
      (select-window win)
      (find-file file))))

(map! :n "-" #'dired-jump)

(after! dired
  (map! :map dired-mode-map
        :n "-"    #'dired-up-directory
        :n "h"    #'dired-up-directory
        :n "H"    #'dired-up-directory
        :n "l"    #'dired-find-file
        :n "L"    #'dired-find-file
        :n "C-s"  #'wdired-change-to-wdired-mode
        :n "C-v"  #'+dired/find-file-vsplit
        :n "gy"   #'+dired/yank-full-path
        :n "gX"   #'+dired/open-externally
        :n "g~"   #'+dired/set-cwd))

(after! wdired
  (map! :map wdired-mode-map
        :niv "C-s" #'wdired-finish-edit))

(map! :leader
      :desc "Find files"              "SPC" #'+search/find-files
      :desc "Buffer symbols"          ";"   #'consult-imenu
      :desc "Workspace symbols"       "'"   #'+search/workspace-symbols
      (:prefix "s"
       :desc "Projects"               "p"   #'projectile-switch-project
       :desc "Resume search"          "R"   #'vertico-repeat
       :desc "Search & replace"       "r"   #'+search/ripgrep-for-replace
       :desc "Project diagnostics"    "x"   #'+diag/list-project
       :desc "Buffer diagnostics"     "X"   #'+diag/list-buffer
       :desc "Help symbol"            "h"   #'helpful-symbol
       :desc "Keymaps"                "k"   #'embark-bindings
       :desc "Man pages"              "M"   #'consult-man
       :desc "Quickfix / errors"      "q"   #'consult-compile-error
       :desc "Notifications/Messages" "n"   #'view-echo-area-messages
       :desc "Buffer symbols"         "v"   #'consult-imenu
       :desc "Workspace symbols"      "V"   #'+search/workspace-symbols))
