alias n="nvim"
alias ed='nvim ~/dotfiles'
alias yz='lfcd'
alias dc="lazydocker"
alias cc='claude --dangerously-skip-permissions'

# GNU ls: --color; BSD ls (macOS): -G
if [[ $OSTYPE == darwin* ]]; then
    alias ls='ls -G'
else
    alias ls='ls --color=auto'
fi

alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias .....='cd ../../../..'
alias bk='cd -'

alias ze='zoxide edit'

alias ta='tmux attach-session'
