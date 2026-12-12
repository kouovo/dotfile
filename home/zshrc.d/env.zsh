# Load the shared KEY=VALUE env files from ~/.config/env (see common.env).
_load_env_file() {
    [[ -r $1 ]] || return 0
    local line key val
    while IFS= read -r line || [[ -n $line ]]; do
        [[ $line =~ '^[[:space:]]*(#|$)' ]] && continue
        key=${line%%=*}
        key=${key//[[:space:]]/}
        val=${line#*=}
        val=${val#\"}
        val=${val%\"}
        val=${val//\$\{HOME\}/$HOME}
        val=${val//\$HOME/$HOME}
        export "$key=$val"
    done <"$1"
}

_load_env_file "$HOME/.config/env/common.env"
case $OSTYPE in
    linux*)  _load_env_file "$HOME/.config/env/linux.env" ;;
    darwin*) _load_env_file "$HOME/.config/env/macos.env" ;;
esac
_load_env_file "$HOME/.config/env/secrets.env"
unfunction _load_env_file
