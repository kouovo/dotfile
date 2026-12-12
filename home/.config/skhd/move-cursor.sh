#!/usr/bin/env bash

yabai -m space --create
index="$(yabai -m query --displays --display | jq '.spaces[-1]')"
yabai -m query --windows | jq 'map(select(.app=="Cursor") | .id) | join(" ")' | tr -d '"' | xargs -n1 -I{} yabai -m window {} --space "${index}"
