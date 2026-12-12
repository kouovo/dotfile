# dotfile

Personal dotfiles for Arch/CachyOS and macOS, managed with
[dotter](https://github.com/SuperCuber/dotter): **a path under `home/` is the same path under `~`**,
deployed as symlinks, so editing a file in `~` edits the repo.

## New machine

```sh
git clone https://github.com/kouovo/dotfile.git ~/dotfiles && ~/dotfiles/install.sh
```

`install.sh` installs the Xcode CLI tools (macOS), downloads dotter into `~/.local/bin`, writes
`.dotter/local.toml` for the current OS, and runs `dotter deploy`:

| Stage | Linux (Arch/CachyOS) | macOS |
|---|---|---|
| `pre_deploy` | paru installs `packages/arch.txt`; clone rime-ice | Homebrew + `brew bundle macos/Brewfile`; clone rime-ice |
| deploy | symlink `common` + `linux` + `ai` | symlink `common` + `macos` + `ai` |
| `post_deploy` | git identity, secrets, Obsidian vault, `environment.d`, GTK theme links, systemd user units | git identity, secrets, Obsidian vault, `macos/defaults.sh`, dark-mode-notify |

Package installs and macOS setup only rerun when their input files **change**
(`scripts/onchange.sh`, state in `~/.local/state/dotfiles/`). Skip package installs with
`DOTFILES_SKIP_PACKAGES=1 dotter deploy`.

After the first deploy:

1. Enable *Settings → Developer → Integrate with 1Password CLI*, then run `scripts/secrets.sh pull`
   (skip if the deploy already pulled the secrets).
2. Log out and back in (Linux), so the graphical session picks up `environment.d`.
3. Redeploy Rime (fcitx5 on Linux, Squirrel on macOS).
4. macOS only, with SIP disabled: `macos/fix-yabai-load-sa.sh`.

## Environment, identity and secrets

All environment variables live in one place, `~/.config/env/`; fish, zsh and (on Linux) the
systemd user session load them.

| File | Contents | In repo |
|---|---|---|
| `common.env` | shared vars, git identity (`GIT_USER_NAME`, `GIT_USER_EMAIL`, `GITHUB_USER`), `OBSIDIAN_VAULT` | yes |
| `linux.env` / `macos.env` | OS-specific vars | yes |
| `secrets.env` | API keys and tokens (mode 600) | **no**, comes from 1Password |

- **Git identity**: `post_deploy` generates `~/.config/git/identity` from `common.env`, and
  `git/config` includes it. Change the values in `common.env`, then run `dotter deploy`. Don't use
  `git config --global`: it replaces the symlink with a plain file. A repo's own `user.email` still
  takes precedence.
- **Secrets**: kept in the 1Password item `Private/dotfiles-env`. The repo only has
  `secrets.env.tpl` with `op://` references.

  ```sh
  scripts/secrets.sh pull   # 1Password -> ~/.config/env/secrets.env
  scripts/secrets.sh push   # after editing secrets.env: upload it and regenerate the template
  ```

  `DOTFILES_OP_VAULT` / `DOTFILES_OP_ITEM` override the vault and item. Configs reference keys as
  `${VAR}`, as in `.npmrc` and the pi `mcp.json`, or read `secrets.env` at runtime (eww lockscreen,
  sketchybar weather). Never commit a plaintext key: a gitleaks pre-commit hook (`.githooks/`,
  enabled by `post_deploy`) blocks commits that contain one.

## Layout

```
.dotter/global.toml    package definitions: common / linux / macos / ai
.dotter/local.toml     packages selected on this machine (not committed)
.dotter/*_deploy.sh    hooks (rendered with handlebars, then run by sh)
.githooks/             pre-commit secret scan (gitleaks)
home/                  mirror of ~
packages/arch.txt      Linux package list
macos/                 Brewfile, defaults.sh, dark-mode theme daemon, yabai SA fix
rime/                  Rime patches (*.custom.yaml) on top of rime-ice
misc/                  fonts, pictures
scripts/               package installers, onchange.sh, secrets.sh, envget.sh
secrets.env.tpl        op:// references for secrets.env
```

The package lists only contain apps whose config lives here, plus the tools those configs call.
The installers never uninstall anything.

## Daily use

```sh
dotter deploy            # apply (after adding/removing files or editing global.toml)
dotter deploy --dry-run  # preview
dotter undeploy          # remove all symlinks
```

- **Edit a config**: edit the file in `~` or under `home/`; no deploy needed.
- **Add a config**: put it under `home/<same path>`. A new top-level entry also needs a line in
  `global.toml`. Then run `dotter deploy`. dotter links individual **files**, so new files a program
  creates under `~/.config/xxx/` are not added to the repo automatically.
- **Remove a config**: delete its line in `global.toml` **and** `git rm -r home/<path>`. Drop its
  package from the package lists, check other configs with `git grep -n <name>`, then run
  `dotter deploy`. A `global.toml` line that points to a missing directory makes the whole deploy fail.
