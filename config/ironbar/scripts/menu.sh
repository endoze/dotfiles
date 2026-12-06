#!/usr/bin/env bash
# Opens and closes menu-bar popups and keeps the owning module's title
# highlighted (CSS class `open`) while its popup is up.
#
# Usage: menu.sh toggle <module>
#        menu.sh run <module> <command...>   close the popup, then run the command
#        menu.sh clear-all                   drop every `open` highlight

bar="${IRONBAR_BAR:-menubar}"
state="${XDG_RUNTIME_DIR:-/tmp}/ironbar-menu"
osd_state="${XDG_RUNTIME_DIR:-/tmp}/ironbar-osd"
mkdir -p "$state"

unmark() {
  ironbar style remove-class "$1" open >/dev/null 2>&1
  rm -f "$state/$1"
}

clear_all() {
  for f in "$state"/*; do
    [ -e "$f" ] && unmark "$(basename "$f")"
  done
}

action="$1"
module="$2"

case "$action" in
  toggle)
    if [ -e "$state/$module" ] && [ "$(ironbar bar "$bar" get-popup-visible)" = "true" ]; then
      ironbar bar "$bar" hide-popup >/dev/null
      unmark "$module"
    else
      clear_all
      # The OSD's hide timer must not close this menu.
      rm -f "$osd_state/open"
      ironbar bar "$bar" show-popup "$module" >/dev/null
      ironbar style add-class "$module" open >/dev/null
      touch "$state/$module"
    fi
    ;;
  run)
    shift 2
    ironbar bar "$bar" hide-popup >/dev/null
    unmark "$module"
    exec "$@"
    ;;
  clear-all)
    clear_all
    ;;
  *)
    echo "usage: menu.sh toggle|run|clear-all <module> [command...]" >&2
    exit 2
    ;;
esac
