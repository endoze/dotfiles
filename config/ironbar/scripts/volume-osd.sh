#!/usr/bin/env bash
# Audio OSD for the ironbar menu bar. Applies a speaker or mic change, then
# shows the volume module's popup (device name, slider, ticks) for two seconds.
#
# Usage: volume-osd.sh raise|lower|mute|micmute
#        volume-osd.sh show            refresh and show without changing anything
#        volume-osd.sh set <percent>   slider drag; keeps the OSD open

bar="${IRONBAR_BAR:-menubar}"
module="volume"
state="${XDG_RUNTIME_DIR:-/tmp}/ironbar-osd"
scripts="$(dirname "$(readlink -f "$0")")"
mkdir -p "$state"

kind="vol"
case "$1" in
  raise)   wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+ ;;
  lower)   wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%- ;;
  mute)    wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
  micmute) wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle; kind="mic" ;;
  show)    ;;
  set)     kind="$(cat "$state/kind" 2>/dev/null || echo vol)" ;;
  *)
    echo "usage: volume-osd.sh raise|lower|mute|micmute|show|set <percent>" >&2
    exit 2
    ;;
esac

if [ "$kind" = "mic" ]; then
  target=@DEFAULT_AUDIO_SOURCE@
else
  target=@DEFAULT_AUDIO_SINK@
fi

set_class() {
  if [ "$2" = "true" ]; then
    ironbar style add-class "$module" "$1" >/dev/null 2>&1
  else
    ironbar style remove-class "$module" "$1" >/dev/null 2>&1
  fi
}

if [ "$1" = "set" ]; then
  wpctl set-volume -l 1.0 "$target" "${2%.*}%"
else
  output=$(wpctl get-volume "$target" 2>/dev/null)
  device=$(wpctl inspect "$target" 2>/dev/null | awk -F'"' '/node.description/ { print $2; exit }')
  muted=false
  echo "$output" | grep -q "MUTED" && muted=true
  vol=$(echo "$output" | awk '{ printf "%.0f", $2 * 100 }')
  shown="$vol"
  [ "$muted" = "true" ] && shown=0

  if [ "$kind" = "mic" ]; then
    low=$'\U000F036D' high=$'\U000F036C'
  else
    low=$'\U000F057F' high=$'\U000F057E'
  fi

  echo "$kind" > "$state/kind"
  "$scripts/volume-level.sh" push "$shown"
  ironbar var set vol_osd_device "$device" >/dev/null
  ironbar var set vol_osd_low "$low" >/dev/null
  ironbar var set vol_osd_high "$high" >/dev/null
  set_class muted "$muted"
  set_class mic "$([ "$kind" = "mic" ] && echo true || echo false)"
fi

# show-popup closes and reopens, which flickers; only open when not already up.
if [ ! -e "$state/open" ] || [ "$(ironbar bar "$bar" get-popup-visible)" != "true" ]; then
  "$scripts/menu.sh" clear-all
  ironbar bar "$bar" show-popup "$module" >/dev/null
  touch "$state/open"
  set_class active true
fi

if [ -f "$state/timer.pid" ]; then
  kill "$(cat "$state/timer.pid")" 2>/dev/null
fi
(
  sleep 2
  if [ -e "$state/open" ]; then
    ironbar bar "$bar" hide-popup >/dev/null
    rm -f "$state/open"
  fi
  set_class active false
  rm -f "$state/timer.pid"
) &
echo $! > "$state/timer.pid"
