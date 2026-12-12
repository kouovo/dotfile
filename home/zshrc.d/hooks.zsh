autoload -Uz add-zsh-hook

show_greeting() {
    python3 ~/zshrc.d/greeting
    add-zsh-hook -d precmd show_greeting
}

add-zsh-hook precmd show_greeting
