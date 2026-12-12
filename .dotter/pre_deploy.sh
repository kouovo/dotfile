# Runs before dotter deploy (rendered with handlebars, then piped to sh)
# Install packages only when the package list changed; set DOTFILES_SKIP_PACKAGES=1 to skip
set -e
cd "{{dotter.current_dir}}"
# Rime: rime-ice + wanxiang grammar model. Runs before files are linked so the
# clone target is still empty; our *.custom.yaml patches are linked afterwards.
{{#if dotter.linux}}
rime="$HOME/.local/share/fcitx5/rime"
{{/if}}
{{#if dotter.macos}}
rime="$HOME/Library/Rime"
{{/if}}
if [ ! -e "$rime" ]; then
    git clone --depth 1 https://github.com/iDvel/rime-ice.git "$rime" \
        || echo "!! could not clone rime-ice into $rime" >&2
elif [ ! -d "$rime/.git" ]; then
    echo "!! $rime exists but is not a rime-ice clone; leaving it alone" >&2
fi
gram="$rime/wanxiang-lts-zh-hans.gram"
if [ -d "$rime" ] && [ ! -f "$gram" ]; then
    echo "==> Downloading the wanxiang grammar model (~400MB)"
    curl -fL --retry 2 -o "$gram.part" \
        https://github.com/amzxyz/RIME-LMDG/releases/download/LTS/wanxiang-lts-zh-hans.gram \
        && mv "$gram.part" "$gram" \
        || { rm -f "$gram.part"; echo "!! grammar model download failed; rerun dotter deploy" >&2; }
fi

[ -n "${DOTFILES_SKIP_PACKAGES:-}" ] && exit 0
{{#if dotter.linux}}
sh scripts/onchange.sh packages-linux packages/arch.txt -- bash scripts/install-packages-linux.sh
{{/if}}
{{#if dotter.macos}}
sh scripts/onchange.sh packages-macos macos/Brewfile -- bash scripts/install-packages-macos.sh \
    || echo "!! brew bundle had failures, see output above (the next deploy will retry)" >&2
{{/if}}
