#!/usr/bin/env bash
set -euo pipefail

# Global: reduce motion and transparency (the most important part)
defaults write com.apple.universalaccess reduceMotion -bool true
defaults write com.apple.universalaccess reduceTransparency -bool true

# Dock: disable bouncing, set hide/show animation time to 0
defaults write com.apple.dock no-bouncing -bool true
defaults write com.apple.dock autohide-delay -float 0
defaults write com.apple.dock autohide-time-modifier -float 0

# Dock: use the plainer "scale" minimize effect
defaults write com.apple.dock mineffect -string scale

# Mission Control / Expose: faster animation (0 can glitch, 0.1 is more stable)
defaults write com.apple.dock expose-animation-duration -float 0.1

# Finder: disable Finder's own animations where possible
defaults write com.apple.finder DisableAllAnimations -bool true

# Scrolling: disable rubber-band bounce (feels stiffer)
defaults write -g NSScrollViewRubberbanding -bool false

defaults write com.apple.screencapture disable-shadow -bool true

sudo mdutil -a -i off

# Restart affected processes to apply the settings
killall Dock 2>/dev/null || true
killall Finder 2>/dev/null || true
