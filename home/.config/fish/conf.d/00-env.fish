# Load the shared KEY=VALUE env files from ~/.config/env (see common.env).
# Runs before config.fish because it lives in conf.d.
function __load_env_file --argument-names file
    test -r $file; or return 0
    while read -l line
        string match -qr '^\s*(#|$)' -- $line; and continue
        set -l kv (string split -m1 = -- $line)
        set -l key (string trim -- $kv[1])
        set -l val (string trim -- "$kv[2]")
        set val (string replace -r '^"(.*)"$' '$1' -- $val)
        set val (string replace -a '${HOME}' $HOME -- $val)
        set val (string replace -a '$HOME' $HOME -- $val)
        set -gx $key $val
    end <$file
end

__load_env_file ~/.config/env/common.env
switch (uname)
    case Linux
        __load_env_file ~/.config/env/linux.env
    case Darwin
        __load_env_file ~/.config/env/macos.env
end
__load_env_file ~/.config/env/secrets.env
functions -e __load_env_file
