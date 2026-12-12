;;; $DOOMDIR/+lsp.el -*- lexical-binding: t; -*-

(dolist (dir '("~/.cargo/bin"
               "~/go/bin"
               "~/.local/share/mise/shims"
               "~/.local/bin"))
  (let ((expanded (expand-file-name dir)))
    (when (file-directory-p expanded)
      (add-to-list 'exec-path expanded)
      (unless (string-match-p (regexp-quote expanded) (or (getenv "PATH") ""))
        (setenv "PATH" (concat expanded ":" (getenv "PATH")))))))

(add-to-list 'auto-mode-alist '("\\.h\\'" . c-mode))
(add-to-list 'auto-mode-alist '("\\.env\\(?:\\..*\\)?\\'" . conf-unix-mode))

(setq treesit-auto-install-grammar 'ask)

(after! eglot
  (add-hook 'eglot-managed-mode-hook
            (defun +lsp--disable-inlay-hints-by-default-h ()
              (when (bound-and-true-p eglot-inlay-hints-mode)
                (eglot-inlay-hints-mode -1))))

  (when (executable-find "vtsls")
    (add-to-list 'eglot-server-programs
                 '((js-mode js-ts-mode tsx-ts-mode typescript-ts-mode typescript-mode)
                   . ("vtsls" "--stdio"))))

  (add-to-list 'eglot-server-programs
               '((c-mode c-ts-mode c++-mode c++-ts-mode)
                 . ("clangd" "--background-index" "--clang-tidy")))

  (when (executable-find "zls")
    (add-to-list 'eglot-server-programs
                 '((zig-mode zig-ts-mode) . ("zls"))))

  (setq-default
   eglot-workspace-configuration
   '(:rust-analyzer
     (:cargo (:allFeatures t
              :loadOutDirsFromCheck t
              :buildScripts (:enable t))
      :checkOnSave t
      :procMacro (:enable t)
      :files (:watcher "client"
              :excludeDirs [".direnv" ".git" ".jj" ".github" ".gitlab"
                            "bin" "node_modules" "target" "venv" ".venv"]))
     :gopls
     (:gofumpt t
      :staticcheck t
      :completeUnimported t
      :usePlaceholders t
      :semanticTokens t
      :analyses (:nilness t :unusedparams t :unusedwrite t :useany t)
      :hints (:assignVariableTypes t
              :compositeLiteralFields t
              :compositeLiteralTypes t
              :constantValues t
              :functionTypeParameters t
              :parameterNames t
              :rangeVariableTypes t)
      :directoryFilters ["-.git" "-.vscode" "-.idea" "-.vscode-test" "-node_modules"])
     :yaml
     (:keyOrdering :json-false
      :format (:enable t)
      :validate t)
     :redhat (:telemetry (:enabled :json-false))
     :json
     (:format (:enable t)
      :validate (:enable t))
     :vtsls
     (:autoUseWorkspaceTsdk t
      :enableMoveToFileCodeAction t
      :experimental (:maxInlayHintLength 30
                     :completion (:enableServerSideFuzzyMatch t))))))

(defun +lsp/definition-smart-split ()
  (interactive)
  (let* ((w (window-body-width))
         (h (window-body-height))
         (win (if (< (- (* 8 w) (* 20 h)) 0)
                  (split-window-below)
                (split-window-right))))
    (select-window win)
    (call-interactively #'+lookup/definition)))

(defun +lsp/source-code-action ()
  (interactive)
  (if (bound-and-true-p eglot--managed-mode)
      (condition-case nil
          (call-interactively #'eglot-code-action-organize-imports)
        (error (call-interactively #'eglot-code-actions)))
    (message "Eglot not active")))

(defun +diag/toggle-display ()
  (interactive)
  (cond ((bound-and-true-p flymake-mode)
         (flymake-mode -1)
         (message "Diagnostics hidden (flymake off)"))
        ((fboundp 'flymake-mode)
         (flymake-mode 1)
         (message "Diagnostics shown (flymake on)"))
        ((bound-and-true-p flycheck-mode)
         (flycheck-mode -1)
         (message "Diagnostics hidden (flycheck off)"))
        ((fboundp 'flycheck-mode)
         (flycheck-mode 1)
         (message "Diagnostics shown (flycheck on)"))))

(defun +lsp/next-word-occurrence (&optional count)
  (interactive "p")
  (when-let* ((sym (thing-at-point 'symbol t)))
    (let ((re (concat "\\_<" (regexp-quote sym) "\\_>"))
          (orig (point)))
      (forward-symbol 1)
      (if (re-search-forward re nil t (or count 1))
          (goto-char (match-beginning 0))
        (goto-char orig)
        (message "No next occurrence of %s" sym)))))

(defun +lsp/prev-word-occurrence (&optional count)
  (interactive "p")
  (when-let* ((sym (thing-at-point 'symbol t)))
    (let ((re (concat "\\_<" (regexp-quote sym) "\\_>"))
          (orig (point)))
      (when (looking-at-p "\\sw\\|\\s_")
        (skip-syntax-backward "w_"))
      (if (re-search-backward re nil t (or count 1))
          (goto-char (match-beginning 0))
        (goto-char orig)
        (message "No previous occurrence of %s" sym)))))

(after! eglot
  (map! :map eglot-mode-map
        :n "gd" #'+lookup/definition
        :n "gD" #'+lsp/definition-smart-split
        :n "gr" #'+lookup/references
        :n "gI" #'+lookup/implementations
        :n "gy" #'eglot-find-typeDefinition))

(map! :n "]]" #'+lsp/next-word-occurrence
      :n "[[" #'+lsp/prev-word-occurrence)

(map! :leader
      (:prefix "c"
       :desc "Code action"        "a" #'eglot-code-actions
       :desc "Source code action" "A" #'+lsp/source-code-action
       :desc "Rename symbol"      "r" #'eglot-rename
       :desc "Format buffer"      "f" #'+format/buffer
       :desc "Line diagnostics"   "x" #'+diag/show-at-point
       :desc "Restart LSP"        "R" #'eglot-reconnect)
      (:prefix "t"
       :desc "Toggle diagnostics" "d" #'+diag/toggle-display
       :desc "Toggle inlay hints" "h" #'eglot-inlay-hints-mode))

(defun +format/enable-on-save ()
  (interactive)
  (setq-local +format-inhibit nil)
  (message "Format-on-save enabled"))

(defun +format/disable-on-save ()
  (interactive)
  (setq-local +format-inhibit t)
  (message "Format-on-save disabled"))

(after! apheleia
  (setf (alist-get 'shfmt apheleia-formatters)
        '("shfmt" "-i" "4" "-filename" filepath))

  (setf (alist-get 'clang-format apheleia-formatters)
        '("clang-format" "--style=file" "--fallback-style=LLVM"
          "-assume-filename" (or (apheleia-formatters-local-buffer-file-name)
                                 (apheleia-formatters-mode-extension)
                                 ".c")))

  (dolist (pair '((c-mode          . clang-format)
                  (c-ts-mode       . clang-format)
                  (c++-mode        . clang-format)
                  (c++-ts-mode     . clang-format)
                  (lua-mode        . stylua)
                  (lua-ts-mode     . stylua)
                  (sh-mode         . shfmt)
                  (bash-ts-mode    . shfmt)
                  (go-mode         . gofumpt)
                  (go-ts-mode      . gofumpt)
                  (zig-mode        . lsp)
                  (zig-ts-mode     . lsp)))
    (setf (alist-get (car pair) apheleia-mode-alist) (cdr pair))))
