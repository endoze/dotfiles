{ config, pkgs, lib, sourceRoot, userConfig, ... }:

{
  xdg.configFile = {
    "hypr".source = config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/hypr";

    # Disable XDG autostart: autostarted .desktop files (e.g. blueman) race our
    # systemd user services and can take the tray's dbus name before the bar. The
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

  # nixpkgs restarts polkitd on most rebuilds, which drops every registered
  # agent, and hyprpolkitagent does not register again on its own. Restart it
  # whenever polkitd's bus name comes back after losing its owner.
  systemd.user.services.hyprpolkitagent-reregister = {
    Unit = {
      Description = "Restart hyprpolkitagent when polkitd restarts";
      After = [
        config.wayland.systemd.target
        "hyprpolkitagent.service"
      ];
      PartOf = [ config.wayland.systemd.target ];
    };
    Service = {
      ExecStart = pkgs.writeShellScript "hyprpolkitagent-reregister" ''
        lost=0
        ${pkgs.glib}/bin/gdbus monitor --system --dest org.freedesktop.PolicyKit1 |
          while read -r line; do
            case "$line" in
              *"does not have an owner"*) lost=1 ;;
              *"is owned by"*)
                if [ "$lost" = 1 ]; then
                  ${pkgs.systemd}/bin/systemctl --user restart hyprpolkitagent.service
                fi
                lost=0
                ;;
            esac
          done
      '';
      Restart = "on-failure";
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  };
}
