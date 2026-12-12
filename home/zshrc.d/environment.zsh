# Homebrew (macOS): PATH, MANPATH, HOMEBREW_PREFIX, ...
if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
fi
export PATH="$HOME/go/bin:$HOME/.cargo/bin:$HOME/.bun/bin:$HOME/.local/bin:$PATH"
export PATH="$HOME/bin:$PATH"

