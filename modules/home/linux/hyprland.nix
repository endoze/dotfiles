{ config, pkgs, lib, sourceRoot, userConfig, ... }:

{
  xdg.configFile = {
    "hypr".source = config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/hypr";

    # Disable XDG autostart: autostarted .desktop files (e.g. blueman) race our
    # systemd user services and can take the tray's dbus name before eww. The
    # template drop-in covers every generated app-*@autostart instance.
    "systemd/user/app-@autostart.service.d/disable.conf".text = ''
      [Unit]
      ConditionPathExists=/nonexistent
    '';
  };

  services.hyprpolkitagent.enable = true;

  # uwsm keeps XDG_SESSION_ID out of user services. Without it the agent can
  # register for a stale session left open on another VT, and pkexec then
  # finds no agent.
  systemd.user.services.hyprpolkitagent.Service.EnvironmentFile = "-%t/uwsm/env_session.conf";
}
