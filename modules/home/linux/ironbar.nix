{ config, pkgs, lib, inputs, userConfig, ... }:

# Ironbar menu bar, built from upstream master. Replaces eww.nix: import one or
# the other, never both, since both claim the StatusNotifierWatcher name for
# the tray.
let
  ironbar = inputs.ironbar.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  home.packages = [
    ironbar
    pkgs.jq
    pkgs.socat
  ];

  xdg.configFile = {
    "ironbar".source = config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/ironbar";
  };

  # Type=dbus: systemd marks the unit started only once ironbar's tray owns
  # org.kde.StatusNotifierWatcher, so tray clients ordered After= this unit
  # find a watcher. If another process already holds the name, ironbar joins
  # it as a host instead and start-up times out.
  systemd.user.services.ironbar = {
    Unit = {
      Description = "Ironbar menu bar";
      Documentation = "https://ironb.ar";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
      ConditionEnvironment = "WAYLAND_DISPLAY";
    };
    Service = {
      Type = "dbus";
      BusName = "org.kde.StatusNotifierWatcher";
      ExecStart = "${ironbar}/bin/ironbar";
      ExecReload = "${ironbar}/bin/ironbar reload";
      Restart = "on-failure";
      RestartSec = "1s";
      TimeoutStartSec = "15s";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };
}
