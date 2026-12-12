#!/usr/bin/env bash
# Bootstrap a new machine:
#   git clone https://github.com/kouovo/dotfile.git ~/dotfiles && ~/dotfiles/install.sh
# 1. Download dotter into ~/.local/bin
# 2. Generate .dotter/local.toml for this OS (kept if it already exists)
# 3. dotter deploy: pre_deploy installs packages -> symlinks -> post_deploy
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
readonly DOTTER_VERSION=v0.13.5

case "$(uname -s)" in
    Linux)  os=linux; asset=dotter-linux-x64-musl ;;
    Darwin) os=macos; asset=dotter-macos-arm64.arm
            xcode-select -p >/dev/null 2>&1 || {
                xcode-select --install
                read -rp "Press Enter once Command Line Tools are installed..."
            } ;;
    *) printf 'Unsupported OS: %s\n' "$(uname -s)" >&2; exit 1 ;;
esac

export PATH="$HOME/.local/bin:$PATH"
if ! command -v dotter >/dev/null 2>&1; then
    echo "==> Downloading dotter $DOTTER_VERSION"
    mkdir -p "$HOME/.local/bin"
    curl -fsSL -o "$HOME/.local/bin/dotter" \
        "https://github.com/SuperCuber/dotter/releases/download/$DOTTER_VERSION/$asset"
    chmod +x "$HOME/.local/bin/dotter"
fi

if [[ ! -f .dotter/local.toml ]]; then
    echo "==> Generating .dotter/local.toml ($os)"
    printf 'packages = ["common", "%s", "ai"]\n' "$os" > .dotter/local.toml
fi

# First deploy: --force replaces existing files in ~ with symlinks
dotter deploy --force -v "$@"
