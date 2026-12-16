function fish_greeting
    python3 ~/.config/fish/greeting
end

set -g fish_key_bindings fish_hybrid_key_bindings

# Inside tmux, Ctrl+D must not exit the shell (which closes the pane):
# it only deletes the char under the cursor. Use `exit` to leave.
function fish_user_key_bindings
    if set -q TMUX
        for mode in default insert visual
            bind -M $mode ctrl-d delete-char
        end
    end
end

fish_add_path /opt/homebrew/bin
fish_add_path /opt/homebrew/sbin
fish_add_path $HOME/go/bin
fish_add_path $HOME/.cargo/bin
fish_add_path $HOME/.bun/bin
fish_add_path $HOME/.local/bin
fish_add_path $HOME/.local/share/bob/nvim-bin

source $HOME/.config/fish/aliases.fish
source $HOME/.config/fish/functions.fish
source $HOME/.config/fish/tide.fish
source $HOME/.config/fish/fzf.fish

if status is-interactive
    source $HOME/.config/fish/init.fish
end

# bun
set --export BUN_INSTALL "$HOME/.bun"
set --export PATH $BUN_INSTALL/bin $PATH

set -gx WASMTIME_HOME "$HOME/.wasmtime"

string match -r ".wasmtime" "$PATH" >/dev/null; or set -gx PATH "$WASMTIME_HOME/bin" $PATH

