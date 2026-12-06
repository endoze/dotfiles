#!/usr/bin/env bash
# Feeds the audio OSD slider, which only reads from a script.
#
# Usage: volume-level.sh [watch]    print the speaker level, then every pushed level
#        volume-level.sh push <n>   record a new level (0-100)

dir="${XDG_RUNTIME_DIR:-/tmp}/ironbar-osd"
level_file="$dir/level"
mkdir -p "$dir"

case "${1:-watch}" in
  push)
    # Append-only, because tail -F misses a rewrite that keeps the file size.
    if [ "$(stat -c %s "$level_file" 2>/dev/null || echo 0)" -gt 65536 ]; then
      : > "$level_file"
    fi
    echo "$2" >> "$level_file"
    ;;
  watch)
    wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null \
      | awk '{ printf "%.0f\n", $2 * 100 }' >> "$level_file"
    exec tail -n1 -F "$level_file" 2>/dev/null
    ;;
  *)
    echo "usage: volume-level.sh [watch] | push <n>" >&2
    exit 2
    ;;
esac
