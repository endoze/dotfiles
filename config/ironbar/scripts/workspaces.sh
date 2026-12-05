#!/usr/bin/env bash
# Drives the ws1..ws5 menu-bar modules from Hyprland's event socket by setting
# their `focused` and `occupied` CSS classes over ironbar IPC. Prints an empty
# line per event: ironbar does not kill watch scripts on exit or reload, so the
# write failing (SIGPIPE) is what ends an orphaned copy.
#
# Stands in for ironbar's workspaces module, which cannot parse Hyprland
# 0.57's special workspaces (https://github.com/JakeStanger/ironbar/issues/1722).

declare -A shown

set_class() {
  if [ "$3" = "true" ]; then
    ironbar style add-class "$1" "$2" >/dev/null 2>&1
  else
    ironbar style remove-class "$1" "$2" >/dev/null 2>&1
  fi
}

apply() {
  local active occupied i focused present
  active=$(hyprctl activeworkspace -j | jq '.id')
  occupied=" $(hyprctl workspaces -j | jq -r '[.[].id | select(. != null) | tostring] | join(" ")') "

  for i in 1 2 3 4 5; do
    focused=false
    present=false
    [ "$i" = "$active" ] && focused=true
    [[ "$occupied" == *" $i "* ]] && present=true

    if [ "${shown[$i]-}" != "$focused/$present" ]; then
      if set_class "ws$i" focused "$focused" && set_class "ws$i" occupied "$present"; then
        shown[$i]="$focused/$present"
      fi
    fi
  done
}

# The ws modules may not exist yet when ironbar starts this script.
for _ in $(seq 1 20); do
  apply
  [ "${#shown[@]}" -eq 5 ] && break
  sleep 0.25
done

SOCKET_PATH="${XDG_RUNTIME_DIR}/hypr/${HYPRLAND_INSTANCE_SIGNATURE}/.socket2.sock"
socat -U - "UNIX-CONNECT:${SOCKET_PATH}" | while read -r line; do
  case "$line" in
    workspace*|focusedmon*|createworkspace*|destroyworkspace*|moveworkspace*)
      apply
      ;;
  esac
  echo
done
