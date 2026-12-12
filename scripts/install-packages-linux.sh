#!/usr/bin/env bash
# Install the packages listed in packages/arch.txt (Arch/CachyOS)
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v paru >/dev/null 2>&1; then
    echo "==> Installing paru"
    if ! sudo pacman -S --needed --noconfirm paru; then
        sudo pacman -S --needed --noconfirm base-devel git
        tmp=$(mktemp -d)
        git clone --depth 1 https://aur.archlinux.org/paru-bin.git "$tmp/paru-bin"
        (cd "$tmp/paru-bin" && makepkg -si --noconfirm)
        rm -rf "$tmp"
    fi
fi

mapfile -t pkgs < <(sed -e 's/#.*//' -e 's/[[:space:]]//g' packages/arch.txt | grep -v '^$')
paru -S --needed --noconfirm "${pkgs[@]}"
