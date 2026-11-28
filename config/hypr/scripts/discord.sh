#!/usr/bin/env bash

# Toggle Discord: launch it if it isn't running, otherwise show/hide its
# special workspace. Discord has no aarch64 Linux build, so ARM machines run
# Vesktop instead. The choice happens here rather than in keybinds.lua because
# os.execute does not work while Hyprland evaluates its Lua config.

if command -v vesktop >/dev/null; then
  APP="vesktop"
  PROCESS="[V]esktop/resources"
else
  APP="discord"
  PROCESS=".[D]iscord-wrapped"
fi

if ps aux | grep -q "$PROCESS"; then
  hyprctl dispatch 'hl.dsp.workspace.toggle_special("discord")'
else
  exec "$APP"
fi
