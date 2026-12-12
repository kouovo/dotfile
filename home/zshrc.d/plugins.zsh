zinit ice compile'(pure|async).zsh' pick'async.zsh' src'pure.zsh'
zinit light sindresorhus/pure

zinit light zsh-users/zsh-completions

autoload -Uz compinit
compinit

function zvm_after_init() {
    source <(fzf --zsh)

    bindkey '^I' fzf-tab-complete
    bindkey -M emacs '^I' fzf-tab-complete
    zvm_bindkey viins '^I' fzf-tab-complete

    zvm_bindkey viins '^R' fzf-history-widget
    zvm_bindkey viins '^T' fzf-file-widget
    zvm_bindkey viins '^[c' fzf-cd-widget
}

function zvm_after_lazy_keybindings() {
    zvm_bindkey vicmd '^R' fzf-history-widget
    zvm_bindkey vicmd '^T' fzf-file-widget
    zvm_bindkey vicmd '^[c' fzf-cd-widget
}

zinit ice depth=1
zinit light jeffreytse/zsh-vi-mode

zinit light Aloxaf/fzf-tab
zinit light zsh-users/zsh-autosuggestions
zinit light zdharma-continuum/fast-syntax-highlighting
