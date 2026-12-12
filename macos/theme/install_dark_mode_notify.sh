#!/usr/bin/env bash
# Install the dark-mode-notify daemon + our dark_mode_changed.sh hook (macOS).
# Run by .dotter/post_deploy.sh via scripts/onchange.sh; must exit non-zero on
# failure so onchange retries on the next deploy.
set -euo pipefail

Repo_Dark_Mode_Notify="https://github.com/pze/dark-mode-notify"
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TARGET_USER="${SUDO_USER:-$USER}"
TARGET_UID=$(id -u "$TARGET_USER")
TARGET_HOME=$(dscl . -read "/Users/$TARGET_USER" NFSHomeDirectory | awk '{print $2}')
LAUNCH_AGENT_ID="ke.bou.dark-mode-notify"
LAUNCH_AGENT_PATH="$TARGET_HOME/Library/LaunchAgents/$LAUNCH_AGENT_ID.plist"

run_privileged() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  else
    sudo "$@"
  fi
}

function build_dark_mode_bin() {
  if [ -f "/usr/local/bin/dark-mode-notify" ]; then
    echo "~> Bin exists"
    return
  fi
  echo "~> Installing dark mode notify daemon"
  local tmp
  tmp=$(mktemp -d)
  echo "~> Clone source repo into $tmp/dark-mode-notify"
  git clone --depth 1 "$Repo_Dark_Mode_Notify" "$tmp/dark-mode-notify"
  cd "$tmp/dark-mode-notify"
  echo "~> Building from source"
  make build
  echo "~> Install to /usr/local/bin/dark-mode-notify"
  run_privileged make install
  cd - >/dev/null
  rm -rf "$tmp"
}

function install_dark_mode_notify() {
  pwd=$(pwd)
  # Apple Silicon Homebrew lives in /opt/homebrew, so /usr/local/bin may not exist
  run_privileged mkdir -p /usr/local/bin
  build_dark_mode_bin
  echo "~> Copy daemon file"
  mkdir -p "$TARGET_HOME/Library/LaunchAgents"
  cp "$SCRIPT_DIR/ke.bou.dark-mode-notify.plist" "$LAUNCH_AGENT_PATH"
  if [ "$(id -u)" -eq 0 ]; then
    chown "$TARGET_USER":staff "$LAUNCH_AGENT_PATH"
  fi
  run_privileged cp "$SCRIPT_DIR/dark_mode_changed.sh" /usr/local/bin/
  run_privileged cp "$SCRIPT_DIR/color_mode.py" /usr/local/bin/
  run_privileged chmod 755 /usr/local/bin/dark_mode_changed.sh
  run_privileged chmod 755 /usr/local/bin/color_mode.py
  echo "~> Launch the daemon"
  launchctl bootout "gui/$TARGET_UID" "$LAUNCH_AGENT_PATH" >/dev/null 2>&1 || true
  launchctl bootstrap "gui/$TARGET_UID" "$LAUNCH_AGENT_PATH"

  cd $pwd
  echo "~> 👌 Done"
}

install_dark_mode_notify
