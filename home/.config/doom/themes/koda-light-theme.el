;;; koda-light-theme.el --- koda.nvim light -*- lexical-binding: t; -*-

(deftheme koda-light)

(load (expand-file-name "koda-common" (file-name-directory (or load-file-name buffer-file-name))) nil t)
(koda-theme-define 'koda-light 'light)

(provide-theme 'koda-light)
;;; koda-light-theme.el ends here
