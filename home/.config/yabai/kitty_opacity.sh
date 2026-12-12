#!/bin/bash

APP_NAME="kitty"
UNFOCUSED_OPACITY=1.0
FOCUSED_OPACITY=1.0

if yabai -m query --windows | jq -e "any(.app == \"$APP_NAME\" and .focused == 1)" >/dev/null; then
  TARGET_OPACITY=$FOCUSED_OPACITY
else
  TARGET_OPACITY=$UNFOCUSED_OPACITY
fi

WINDOW_IDS=$(yabai -m query --windows | jq -r ".[] | select(.app == \"$APP_NAME\").id")
if [ -z "$WINDOW_IDS" ]; then
  exit 0
fi

echo "$WINDOW_IDS" | while read -r id; do
  if yabai -m query --windows --window "$id" >/dev/null 2>&1; then
    yabai -m window "$id" --opacity "$TARGET_OPACITY"
  fi
done
