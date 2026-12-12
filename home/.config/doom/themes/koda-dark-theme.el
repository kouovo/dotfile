;;; koda-dark-theme.el --- koda.nvim dark -*- lexical-binding: t; -*-

(deftheme koda-dark)

(load (expand-file-name "koda-common" (file-name-directory (or load-file-name buffer-file-name))) nil t)
(koda-theme-define 'koda-dark 'dark)

(provide-theme 'koda-dark)
;;; koda-dark-theme.el ends here
