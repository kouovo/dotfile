;;; $DOOMDIR/+editing.el -*- lexical-binding: t; -*-

(after! evil-easymotion
  (map! :m "gs" nil))

(after! evil-surround
  (map! :n "gsa" #'evil-surround-region
        :v "gsa" #'evil-surround-region
        :n "gsd" #'evil-surround-delete
        :n "gsr" #'evil-surround-change))

(defun +edit/move-line-down ()
  (interactive)
  (let ((col (current-column)))
    (save-excursion
      (forward-line 1)
      (unless (eobp)
        (transpose-lines 1)))
    (forward-line 1)
    (indent-according-to-mode)
    (move-to-column col)))

(defun +edit/move-line-up ()
  (interactive)
  (unless (<= (line-number-at-pos) 1)
    (let ((col (current-column)))
      (transpose-lines 1)
      (forward-line -2)
      (indent-according-to-mode)
      (move-to-column col))))

(defun +edit/move-region-down (beg end)
  (interactive "r")
  (let* ((start (save-excursion (goto-char beg) (line-beginning-position)))
         (finish (save-excursion
                   (goto-char end)
                   (if (and (> end beg) (bolp)) (point) (min (point-max) (1+ (line-end-position)))))))
    (when (< finish (point-max))
      (let* ((text (delete-and-extract-region start finish))
             (next-end (save-excursion (goto-char start) (min (point-max) (1+ (line-end-position))))))
        (goto-char next-end)
        (unless (or (bolp) (eq (char-before) ?\n))
          (insert "\n"))
        (let ((new-beg (point)))
          (insert text)
          (let ((new-end (point)))
            (indent-region new-beg new-end)
            (evil-visual-line new-beg (max new-beg (1- new-end)))))))))

(defun +edit/move-region-up (beg end)
  (interactive "r")
  (let* ((start (save-excursion (goto-char beg) (line-beginning-position)))
         (finish (save-excursion
                   (goto-char end)
                   (if (and (> end beg) (bolp)) (point) (min (point-max) (1+ (line-end-position)))))))
    (when (> start (point-min))
      (let* ((text (delete-and-extract-region start finish))
             (prev-beg (save-excursion (goto-char start) (forward-line -1) (line-beginning-position))))
        (goto-char prev-beg)
        (let ((new-beg (point)))
          (insert text)
          (let ((new-end (point)))
            (indent-region new-beg new-end)
            (evil-visual-line new-beg (max new-beg (1- new-end)))))))))

(map! :n "M-j" #'+edit/move-line-down
      :n "M-k" #'+edit/move-line-up
      :n "M-h" #'evil-shift-left-line
      :n "M-l" #'evil-shift-right-line
      :v "M-j" #'+edit/move-region-down
      :v "M-k" #'+edit/move-region-up
      :v "M-h" #'+evil/shift-left
      :v "M-l" #'+evil/shift-right)

(defconst +spider--subword-re
  "\\(?:[A-Z]+[a-z]+\\|[A-Z]+\\|[a-z]+\\|[0-9]+\\|\\cC+\\|\\cH+\\|\\cK+\\)")

(defun +spider--token-bounds-at (pos)
  (let ((case-fold-search nil))
    (save-excursion
      (goto-char pos)
      (when (looking-at "[A-Za-z0-9]\\|\\cC\\|\\cH\\|\\cK")
        (let ((ch (char-after pos)))
          (cond
           ((and (>= ch ?0) (<= ch ?9))
            (let ((beg (progn (skip-chars-backward "0-9") (point)))
                  (end (progn (skip-chars-forward "0-9") (point))))
              (cons beg end)))
           ((string-match-p "\\cC\\|\\cH\\|\\cK" (char-to-string ch))
            (let ((beg (progn (skip-syntax-backward "w") (point)))
                  (end (progn (skip-syntax-forward "w") (point))))
              (cons beg end)))
           (t
            (let ((run-beg (progn (skip-chars-backward "A-Za-z") (point)))
                  (run-end (progn (skip-chars-forward "A-Za-z") (point)))
                  (cur nil)
                  (found nil))
              (goto-char run-beg)
              (while (and (< (point) run-end) (not found))
                (let ((sb (point))
                      (se nil))
                  (cond
                   ((looking-at "[A-Z]\\{2,\\}[a-z]")
                    (re-search-forward "[A-Z]+")
                    (backward-char 1)
                    (setq se (point)))
                   ((looking-at "[A-Z][a-z]+")
                    (re-search-forward "[A-Z][a-z]+")
                    (setq se (point)))
                   ((looking-at "[A-Z]+")
                    (re-search-forward "[A-Z]+")
                    (setq se (point)))
                   (t
                    (re-search-forward "[a-z]+")
                    (setq se (point))))
                  (setq cur (cons sb se))
                  (when (and (>= pos sb) (< pos se))
                    (setq found cur))))
              found))))))))

(defun +spider--next-subword-beg ()
  (let ((case-fold-search nil)
        (bounds (+spider--token-bounds-at (point))))
    (when bounds
      (goto-char (cdr bounds)))
    (if (re-search-forward "[A-Za-z0-9]\\|\\cC\\|\\cH\\|\\cK" nil t)
        (goto-char (match-beginning 0))
      (goto-char (point-max)))))

(defun +spider--next-subword-end ()
  (let ((case-fold-search nil))
    (when (< (point) (point-max))
      (forward-char 1))
    (unless (+spider--token-bounds-at (point))
      (if (re-search-forward "[A-Za-z0-9]\\|\\cC\\|\\cH\\|\\cK" nil t)
          (goto-char (match-beginning 0))
        (goto-char (point-max))))
    (when-let* ((bounds (+spider--token-bounds-at (point))))
      (goto-char (max (car bounds) (1- (cdr bounds)))))))

(defun +spider--prev-subword-beg ()
  (let ((case-fold-search nil))
    (when (> (point) (point-min))
      (backward-char 1))
    (if-let* ((bounds (+spider--token-bounds-at (point))))
        (goto-char (car bounds))
      (if (re-search-backward "[A-Za-z0-9]\\|\\cC\\|\\cH\\|\\cK" nil t)
          (when-let* ((b (+spider--token-bounds-at (point))))
            (goto-char (car b)))
        (goto-char (point-min))))))

(defun +spider--prev-subword-end ()
  (let ((case-fold-search nil))
    (when-let* ((bounds (+spider--token-bounds-at (point))))
      (goto-char (car bounds)))
    (if (re-search-backward "[A-Za-z0-9]\\|\\cC\\|\\cH\\|\\cK" nil t)
        (goto-char (match-beginning 0))
      (goto-char (point-min)))))

(after! evil
  (evil-define-motion +spider/w (count)
    :type exclusive
    (let ((n (or count 1)))
      (if (and (evil-operator-state-p) (eq evil-this-operator 'evil-change))
          (progn
            (dotimes (_ n) (+spider--next-subword-end))
            (when (< (point) (point-max)) (forward-char 1)))
        (dotimes (_ n) (+spider--next-subword-beg)))))

  (evil-define-motion +spider/e (count)
    :type inclusive
    (dotimes (_ (or count 1)) (+spider--next-subword-end)))

  (evil-define-motion +spider/b (count)
    :type exclusive
    (dotimes (_ (or count 1)) (+spider--prev-subword-beg)))

  (evil-define-motion +spider/ge (count)
    :type inclusive
    (dotimes (_ (or count 1)) (+spider--prev-subword-end)))

  (map! :nvo "w"  #'+spider/w
        :nvo "e"  #'+spider/e
        :nvo "b"  #'+spider/b
        :nvo "ge" #'+spider/ge))

(map! :leader
      :desc "Yank history" "p" #'consult-yank-pop)
(after! projectile
  (map! :leader
        :desc "Project" "P" projectile-command-map))

(map! :n "[y" #'evil-paste-pop
      :n "]y" #'evil-paste-pop-next)

(after! evil-mc
  (dolist (cmd '(+spider/w +spider/e +spider/b +spider/ge
                 +evil/next-line-or-visual +evil/previous-line-or-visual))
    (setf (alist-get cmd evil-mc-custom-known-commands)
          '((:default . evil-mc-execute-default-call-with-count)))))

(map! :nv "<up>"   #'evil-mc-make-cursor-move-prev-line
      :nv "<down>" #'evil-mc-make-cursor-move-next-line
      :v  "I"      #'evil-mc-make-cursor-in-visual-selection-beg
      :v  "A"      #'evil-mc-make-cursor-in-visual-selection-end)

(map! :leader
      :desc "MC add next match" "n" #'evil-mc-make-and-goto-next-match
      :desc "MC add prev match" "N" #'evil-mc-make-and-goto-prev-match
      :desc "MC match all"      "A" #'evil-mc-make-all-cursors)

(use-package! colorful-mode
  :hook (prog-mode . colorful-mode)
  :hook (css-mode . colorful-mode)
  :hook (conf-mode . colorful-mode)
  :config
  (setq colorful-use-prefix t
        colorful-prefix-string "■ "
        colorful-only-strings nil))

(after! smartparens
  (sp-local-pair '(rust-mode rust-ts-mode) "'" nil :actions nil))
