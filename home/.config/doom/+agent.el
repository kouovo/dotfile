;;; +agent.el -*- lexical-binding: t; -*-
;;
;; Minimal sidekick.nvim-style AI CLI integration on top of ghostel:
;; a per-project side terminal running an agent CLI, plus commands to send
;; file/line/region context into it.

(defvar +agent-tools
  '(("claude" . "claude")
    ("codex"  . "codex")
    ;; Regular mode writes to the terminal scrollback, so ghostel copy-mode and
    ;; evil search work over the whole conversation.
    ("pi"     . "pi --tui-mode regular"))
  "Alist of (NAME . COMMAND) for agent CLIs.")

(defvar +agent-default-tool "claude"
  "Tool used when no tool has been picked for the project yet.")

(defvar +agent-width 0.4
  "Width of the agent side window (fraction of frame).")

(defvar +agent-startup-delay 2.0
  "Seconds to wait before sending text to a freshly started agent.")

(defvar +agent--project-tool (make-hash-table :test #'equal)
  "Project root -> last used tool name.")

(defvar +agent--target (make-hash-table :test #'equal)
  "Project root -> agent buffer that sends go to.")

(defvar-local +agent--root-of nil "Project root of this agent buffer.")
(put '+agent--root-of 'permanent-local t)

;;; Helpers

(defun +agent--root ()
  (expand-file-name (or (doom-project-root) default-directory)))

(defun +agent--tool (&optional pick)
  "Return tool name for the current project. Prompt if PICK."
  (let ((root (+agent--root)))
    (if pick
        (puthash root (completing-read "Agent: " +agent-tools nil t) +agent--project-tool)
      (gethash root +agent--project-tool +agent-default-tool))))

(defun +agent--buffer-name (tool root)
  (format "*agent:%s:%s*" tool
          (file-name-nondirectory (directory-file-name root))))

(defun +agent--live-p (buf)
  (and (buffer-live-p buf) (process-live-p (get-buffer-process buf))))

(defun +agent--buffers (&optional root)
  "Live agent buffers, optionally only those of ROOT."
  (seq-filter (lambda (b)
                (let ((r (buffer-local-value '+agent--root-of b)))
                  (and r (+agent--live-p b) (or (null root) (equal r root)))))
              (buffer-list)))

(defun +agent--target-buffer (root)
  "Current target agent of ROOT, falling back to any live one."
  (let ((b (gethash root +agent--target)))
    (if (+agent--live-p b) b (car (+agent--buffers root)))))

(defun +agent--choose (&optional all)
  "Prompt for an agent of this project (ALL: every project); make it the target."
  (let* ((root (+agent--root))
         (bufs (+agent--buffers (unless all root)))
         (names (mapcar #'buffer-name bufs)))
    (unless bufs (user-error "No running agent (SPC o a n to start one)"))
    (let ((buf (if (cdr bufs)
                   (get-buffer (completing-read "Target agent: " names nil t))
                 (car bufs))))
      (puthash root buf +agent--target)
      buf)))

(defun +agent--start (tool root)
  "Start TOOL in ROOT, return the new buffer.
The buffer is displayed *before* the process starts so the PTY gets the
side-window size immediately (no resize + full TUI redraw afterwards)."
  (require 'ghostel)
  (let* ((buf (generate-new-buffer (+agent--buffer-name tool root)))
         (cmd (alist-get tool +agent-tools nil nil #'equal)))
    (+agent--show buf)
    (with-current-buffer buf
      (setq default-directory root)
      ;; Run through the shell so PATH lookup and arguments in CMD behave
      ;; as typed. `ghostel-kill-buffer-on-exit' (default t) cleans up.
      (ghostel-exec buf shell-file-name (list "-c" (concat "exec " cmd)))
      (setq +agent--root-of root))
    (puthash root buf +agent--target)
    buf))

(defun +agent--ensure (&optional new)
  "Return (BUFFER . FRESH-P) for the project's target agent.
Start one if none is running, or if NEW (then prompt for the tool)."
  (let* ((root (+agent--root))
         (buf (and (not new) (+agent--target-buffer root))))
    (if buf
        (cons buf nil)
      (cons (+agent--start (+agent--tool new) root) t))))

(defun +agent--show (buf &optional focus)
  (let ((win (display-buffer buf)))
    (when (and focus win)
      (select-window win)
      (when (bound-and-true-p evil-local-mode) (evil-insert-state)))
    win))

(defun +agent--send (text &optional submit focus)
  "Send TEXT to the project's target agent. Press RET if SUBMIT.
With a prefix arg on the calling command, pick the target first."
  (when current-prefix-arg (+agent--choose))
  (pcase-let ((`(,buf . ,fresh) (+agent--ensure)))
    (+agent--show buf focus)
    (let ((send (lambda ()
                  (when (buffer-live-p buf)
                    (with-current-buffer buf
                      (ghostel-paste-string text)
                      (when submit (ghostel-send-key "return")))))))
      (if fresh
          (run-at-time +agent-startup-delay nil send)
        (funcall send)))))

(defun +agent--file ()
  (when-let ((file (buffer-file-name)))
    (file-relative-name file (+agent--root))))

(defun +agent--this ()
  "Context string for the cursor position or active region."
  (let ((file (or (+agent--file) (user-error "Buffer is not visiting a file"))))
    (if (use-region-p)
        (let ((beg (line-number-at-pos (region-beginning)))
              (end (line-number-at-pos (max (region-beginning) (1- (region-end))))))
          (if (= beg end)
              (format "@%s:L%d" file beg)
            (format "@%s:L%d-%d" file beg end)))
      (format "@%s:L%d" file (line-number-at-pos)))))

(defun +agent--selection ()
  (unless (use-region-p) (user-error "No active region"))
  (let ((text (buffer-substring-no-properties (region-beginning) (region-end)))
        (lang (string-remove-suffix "-mode" (symbol-name major-mode))))
    (format "%s\n```%s\n%s\n```\n" (+agent--this) lang text)))

(defun +agent--deactivate ()
  (when (use-region-p) (deactivate-mark))
  (when (and (bound-and-true-p evil-local-mode) (evil-visual-state-p))
    (evil-normal-state)))

;;; Commands

(defun +agent/toggle ()
  "Toggle the target agent's side window."
  (interactive)
  (let* ((buf (+agent--target-buffer (+agent--root)))
         (win (and buf (get-buffer-window buf))))
    (if win
        (delete-window win)
      (+agent--show (car (+agent--ensure)) t))))

(defun +agent/new ()
  "Start another agent (pick the tool) and make it the target."
  (interactive)
  (+agent--show (car (+agent--ensure t)) t))

(defun +agent/select (&optional all)
  "Pick the target agent for sends. With prefix arg, list all projects."
  (interactive "P")
  (let ((buf (+agent--choose all)))
    ;; Swap the visible agent window to the new target.
    (dolist (b (+agent--buffers))
      (unless (eq b buf)
        (when-let ((w (get-buffer-window b))) (delete-window w))))
    (+agent--show buf)
    (message "Agent target: %s" (buffer-name buf))))

(defun +agent/focus ()
  "Focus the agent window, opening it if needed."
  (interactive)
  (+agent--show (car (+agent--ensure)) t))

(defun +agent/send-this ()
  "Send file:line (or line range of region) reference."
  (interactive)
  (let ((s (+agent--this)))
    (+agent--deactivate)
    (+agent--send (concat s " "))))

(defun +agent/send-file ()
  "Send current file reference."
  (interactive)
  (+agent--send (concat "@" (or (+agent--file) (user-error "No file")) " ")))

(defun +agent/send-selection ()
  "Send selected text with location."
  (interactive)
  (let ((s (+agent--selection)))
    (+agent--deactivate)
    (+agent--send s)))

(defun +agent/prompt ()
  "Ask a question with current context and submit it."
  (interactive)
  (let* ((ctx (if (buffer-file-name) (+agent--this) ""))
         (q (read-string (format "Ask agent%s: "
                                 (if (string-empty-p ctx) "" (format " [%s]" ctx))))))
    (+agent--deactivate)
    (+agent--send (string-trim (concat ctx " " q)) t)))

(defun +agent/kill ()
  "Kill the target agent. With prefix arg, pick which."
  (interactive)
  (when-let ((buf (if current-prefix-arg (+agent--choose)
                    (+agent--target-buffer (+agent--root)))))
    (let ((kill-buffer-query-functions nil))
      (kill-buffer buf))))

;;; Display & keys

;; Whichever agent window you last focused becomes the target.
(defun +agent--track-target (&rest _)
  (let ((b (window-buffer (selected-window))))
    (when-let ((root (buffer-local-value '+agent--root-of b)))
      (puthash root b +agent--target))))
(add-hook 'window-selection-change-functions #'+agent--track-target)

(set-popup-rule! "^\\*agent:"
  :side 'right :size +agent-width :select nil :quit nil :ttl nil :modeline t)

(map! :leader
      (:prefix ("o" . "open")
       (:prefix ("a" . "agent")
        :desc "Toggle"         "a" #'+agent/toggle
        :desc "New agent"      "n" #'+agent/new
        :desc "Select target"  "s" #'+agent/select
        :desc "Focus"          "f" #'+agent/focus
        :desc "Send this"      "t" #'+agent/send-this
        :desc "Send file"      "F" #'+agent/send-file
        :desc "Send selection" "v" #'+agent/send-selection
        :desc "Prompt"         "p" #'+agent/prompt
        :desc "Kill"           "k" #'+agent/kill)))
