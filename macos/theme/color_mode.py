#!/usr/bin/env python3

import os
import sys
import subprocess
import json
import logging
import signal
from pathlib import Path
from typing import Optional, Dict, List, Union
from dataclasses import dataclass
from enum import Enum

# author: https://github.com/olimorris/dotfiles/blob/main/commands/color_mode.py


class ColorMode(Enum):
    """Color mode enumeration"""
    DARK = "dark"
    LIGHT = "light"


@dataclass
class Config:
    """Configuration settings for color mode switching"""
    kitty_path: Path = Path.home() / ".config/kitty"
    tmux_path: Path = Path.home() / ".config/tmux"
    nvim_path: Path = Path.home() / ".config/nvim"
    claude_path: Path = Path.home() / ".claude"

    # Binary paths
    fish_bin: str = "/opt/homebrew/bin/fish"
    tmux_bin: str = "/opt/homebrew/bin/tmux"
    sketchybar_bin: str = "/opt/homebrew/bin/sketchybar"

    # App processing order
    apps: List[str] = None

    def __post_init__(self):
        if self.apps is None:
            self.apps = [
                "tmux",
                "sketchybar",
            ]


class ColorModeManager:
    """Main class for managing color mode switching across applications"""

    def __init__(self, config: Optional[Config] = None):
        self.config = config or Config()
        self.logger = self._setup_logging()

    def _setup_logging(self) -> logging.Logger:
        """Setup logging configuration"""
        logger = logging.getLogger('color_mode')
        logger.setLevel(logging.INFO)

        if not logger.handlers:
            handler = logging.StreamHandler()
            formatter = logging.Formatter('%(levelname)s: %(message)s')
            handler.setFormatter(formatter)
            logger.addHandler(handler)

        return logger

    def _validate_mode(self, mode: str) -> ColorMode:
        """Validate and convert mode string to ColorMode enum"""
        if mode not in [ColorMode.DARK.value, ColorMode.LIGHT.value]:
            raise ValueError(f"Invalid mode: {mode}. Must be 'dark' or 'light'")
        return ColorMode(mode)

    def _find_binary(self, binary_name: str, default_path: str) -> Optional[str]:
        """Find binary path, falling back to 'which' command"""
        if Path(default_path).exists():
            return default_path

        try:
            result = subprocess.run(
                ["which", binary_name],
                capture_output=True,
                text=True,
                check=True
            )
            return result.stdout.strip()
        except subprocess.CalledProcessError:
            self.logger.error(f"Cannot find {binary_name} binary")
            return None


    def app_tmux(self, mode: ColorMode) -> bool:
        """Update tmux theme"""
        tmux_bin = self._find_binary("tmux", self.config.tmux_bin)
        if not tmux_bin:
            return False

        config_file = self.config.tmux_path / "tmux.conf"
        if not config_file.exists():
            self.logger.error(f"tmux config file not found: {config_file}")
            return False

        try:
            # Check if tmux server is running
            subprocess.run(
                [tmux_bin, "list-sessions"],
                capture_output=True,
                check=True
            )
        except subprocess.CalledProcessError:
            self.logger.warning("tmux server not running, cannot reload config")
            return False

        try:
            result = subprocess.run(
                [tmux_bin, "source-file", str(config_file)],
                capture_output=True,
                text=True,
                check=True
            )

            self.logger.info(f"Updated tmux config ({mode.value} mode)")
            return True

        except subprocess.CalledProcessError as e:
            self.logger.error(f"Failed to reload tmux config: {e.stderr}")
            return False

    def app_neovim(self, mode: ColorMode) -> bool:
        """Update Neovim theme"""
        try:
            import pynvim
        except ImportError:
            self.logger.warning("pynvim module not installed, skipping neovim theme switching")
            return False

        nvim_config = self.config.nvim_path / "lua/settings_env.lua"

        # Create config file if it doesn't exist
        nvim_config.parent.mkdir(parents=True, exist_ok=True)
        nvim_config.touch()

        # Write background setting
        nvim_contents = f'vim.o.background = "{mode.value}"'
        nvim_config.write_text(nvim_contents)

        try:
            # Try to update running neovim instances
            servers = subprocess.run(
                ["nvr", "--serverlist"],
                capture_output=True,
                text=True,
                check=True
            )

            def timeout_handler(signum, frame):
                raise TimeoutError("Neovim connection timeout")

            signal.signal(signal.SIGALRM, timeout_handler)
            signal.alarm(2)  # 2 second timeout

            try:
                for server in servers.stdout.splitlines():
                    if server.strip():
                        try:
                            nvim = pynvim.attach("socket", path=server.strip())
                            nvim.command(f"set background={mode.value}")
                            self.logger.info(f"Updated running neovim instance: {server}")
                        except Exception as e:
                            self.logger.warning(f"Failed to update neovim instance {server}: {e}")
            finally:
                signal.alarm(0)

        except (subprocess.CalledProcessError, FileNotFoundError):
            self.logger.info("nvr command not found, skipping live neovim theme switching")
        except TimeoutError:
            self.logger.warning("Neovim connection timeout")

        self.logger.info(f"Updated Neovim theme to {mode.value} mode")
        return True

    def app_fish(self, mode: ColorMode) -> bool:
        """Update Fish shell theme"""
        fish_bin = self._find_binary("fish", self.config.fish_bin)
        if not fish_bin:
            return False

        try:
            result = subprocess.run(
                [fish_bin, "-c",
                 f"set -U CURRENT_THEME {mode.value}; set -U RELOAD_CONFIG (date +%s); and echo 'Success'"],
                capture_output=True,
                text=True,
                check=True
            )

            if "Success" in result.stdout:
                self.logger.info(f"Updated Fish theme to {mode.value} mode")
                return True
            else:
                self.logger.warning("Fish theme update may have failed")
                return False

        except subprocess.CalledProcessError as e:
            self.logger.error(f"Failed to update Fish theme: {e}")
            return False

    def app_sketchybar(self, mode: ColorMode) -> bool:
        """Update Sketchybar theme"""
        sketchybar_bin = self._find_binary("sketchybar", self.config.sketchybar_bin)
        if not sketchybar_bin:
            return False

        try:
            subprocess.run([sketchybar_bin, "--reload"], check=True)
            self.logger.info(f"Reloaded Sketchybar for {mode.value} mode")
            return True
        except subprocess.CalledProcessError as e:
            self.logger.error(f"Failed to reload Sketchybar: {e}")
            return False

    def app_claude(self, mode: ColorMode) -> bool:
        """Update Claude Code theme configuration"""
        claude_config_path = self.config.claude_path / "settings.json"

        if not claude_config_path.exists():
            self.logger.warning(f"Claude config file not found: {claude_config_path}")
            return False

        try:
            # Read current settings
            with open(claude_config_path, 'r', encoding='utf-8') as f:
                settings = json.load(f)

            # Update theme
            settings['theme'] = mode.value

            # Write back to file
            with open(claude_config_path, 'w', encoding='utf-8') as f:
                json.dump(settings, f, indent=2, ensure_ascii=False)

            self.logger.info(f"Updated Claude Code theme to {mode.value} mode")
            return True

        except Exception as e:
            self.logger.error(f"Failed to update Claude Code theme: {e}")
            return False

    def run_apps(self, mode: Optional[str] = None) -> Dict[str, bool]:
        """Run theme updates for all configured applications"""
        if mode is None:
            mode = self.get_mode()

        try:
            color_mode = self._validate_mode(mode)
        except ValueError as e:
            self.logger.error(e)
            return {}

        results = {}

        for app in self.config.apps:
            app_method = getattr(self, f"app_{app}", None)
            if app_method:
                try:
                    results[app] = app_method(color_mode)
                except Exception as e:
                    self.logger.error(f"Failed to update {app}: {e}")
                    results[app] = False
            else:
                self.logger.warning(f"No handler found for app: {app}")
                results[app] = False

        return results

    def get_mode(self) -> str:
        """Get current color mode from environment"""
        darkmode = os.environ.get("DARKMODE", "1")
        self.logger.info(f"Environment DARKMODE: {darkmode}")

        if darkmode in ("1", 1):
            return ColorMode.DARK.value
        else:
            return ColorMode.LIGHT.value


def main():
    """Main entry point"""
    manager = ColorModeManager()

    try:
        if len(sys.argv) > 1:
            mode = sys.argv[1]
            manager.logger.info(f"Running with specified mode: {mode}")
            results = manager.run_apps(mode)
        else:
            manager.logger.info("Running with environment mode")
            results = manager.run_apps()

        # Log results summary
        success_count = sum(1 for success in results.values() if success)
        total_count = len(results)
        manager.logger.info(f"Theme update completed: {success_count}/{total_count} apps updated successfully")

    except Exception as e:
        manager.logger.error(f"Unexpected error: {e}")
        sys.exit(1)


if __name__ == "__main__":
    main()

