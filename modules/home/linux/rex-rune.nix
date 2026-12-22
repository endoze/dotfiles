/**
  Rex Rune desktop client preferences. Each switch deep-merges `settings`
  into the app's `workspace.json` and leaves its other keys (open sessions,
  sidebar, window size) alone. Changing one of these keys in the app lasts
  until the next switch. Key bindings come from the rex server's `init.lua`
  (`config/rex/init.lua`). `config/rex-rune/shortcuts.json` holds only
  Rune-specific overrides on top, linked in place because the app reads that
  file and never writes it.
*/
{ config, lib, pkgs, userConfig, systemConfig, ... }:

let
  /** `workspace.json` keys to enforce. Sizes are logical pixels before `ui_scale`. */
  settings = {
    agent_session_naming = false;
    chrome_theme = "ghostty:One-Dark";
    font_fallbacks = [ ];
    font_family = "Monaspace Neon NF";
    font_size = 16.8;
    generated_titles = false;
    hosts = [
      {
        collapsed = false;
        endpoint = "unix:///run/user/1000/rex/server.sock";
        label = systemConfig.hostName;
      }
    ];
    interface = {
      fade_inactive_pane_headers = false;
      fade_pane_headers_in_inactive_window = false;
      tab_icon_color = "active_pane";
      tab_icon_count = 1;
      tabs_fill_available_space = false;
      toolbar = "on_hover";
    };
    notice_position = "top_right";
    notifications = {
      blocked = true;
      done = true;
      error = true;
      program_messages = true;
      show_in_tabs = true;
      system_notifications = true;
      working = false;
    };
    pane_density = "comfortable";
    pane_header = "auto";
    pane_padding = 8.0;
    terminal = {
      copy_on_selection = true;
      cursor_force = false;
      cursor_style = "block";
      font = {
        bold_italic = "both";
        line_height = 0;
        spacing = 0;
        spacing_unit = "px";
        style = "regular";
      };
      key_sequence_hints = true;
      primary_selection = false;
      selection_background = "theme";
      selection_foreground = "theme";
      selection_rounded = false;
    };
    terminal_theme = "follow_chrome";
    ui_scale = 1.3;
    # Nix pins the version, so an in-app update can't apply.
    updates = {
      check = false;
      install_automatically = false;
    };
    vertical_tabs = true;
  };

  /** Deep-merges `settings` into the file given as $1, creating it if missing. */
  apply = pkgs.writeShellApplication {
    name = "rex-rune-settings";
    runtimeInputs = [ pkgs.coreutils pkgs.jq pkgs.util-linux ];
    text = ''
      file="$1"
      mkdir -p "$(dirname "$file")"
      # Rex Rune holds this lock while it rewrites the file.
      exec 9>"$file.lock"
      flock 9
      current='{}'
      if [ -s "$file" ]; then
        current=$(cat "$file")
      fi
      jq --argjson settings ${lib.escapeShellArg (builtins.toJSON settings)} \
        '. * $settings' <<<"$current" >"$file.hm.tmp"
      mv "$file.hm.tmp" "$file"
    '';
  };
in
{
  xdg.configFile."rex-rune/shortcuts.json" = {
    source = config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/rex-rune/shortcuts.json";
    force = true;
  };

  home.activation.rexRuneSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${lib.getExe apply} ${lib.escapeShellArg "${config.xdg.configHome}/rex-rune/workspace.json"}
  '';
}
