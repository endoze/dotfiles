{ config, pkgs, lib, sourceRoot, userConfig, ... }:

let
  # eww 0.6.0 queues instead of failing when another process holds the
  # org.kde.StatusNotifierWatcher name, which leaves the tray empty. This
  # returns only once eww has won that race.
  eww-start = pkgs.writeShellScript "eww-start" ''
    set -euo pipefail

    # eww-daemon.service is Type=simple, so systemd marks it active the moment
    # the process is forked -- before the IPC socket is up. Ping the daemon
    # until it answers before trying to open the bar.
    for _ in $(seq 1 100); do
      if ${pkgs.eww}/bin/eww ping >/dev/null 2>&1; then break; fi
      sleep 0.1
    done

    # Idempotent: on a home-manager switch the daemon often persists with the
    # bar already open, and `eww open bar` errors in that case -- which, under
    # `set -e`, would fail this unit and (via the applets' dependency) tear the
    # whole tray down. Only open if it isn't already mapped.
    if ! ${pkgs.eww}/bin/eww active-windows 2>/dev/null | ${pkgs.gnugrep}/bin/grep -q '^bar:'; then
      ${pkgs.eww}/bin/eww open bar
    fi

    # Wait until eww owns both org.kde.StatusNotifierWatcher and a
    # StatusNotifierHost-* name on the same connection (== eww won the race).
    # NB: awk must NOT `exit` on first match. busctl --user list emits a large,
    # growing list (eww leaks a StatusNotifierHost-PID-N name per bar open), and
    # an early awk exit closes the pipe while busctl is still writing -> busctl
    # dies on SIGPIPE -> with `pipefail` the pipeline is non-zero -> the
    # `var=$(...)` assignment fails -> `set -e` kills this script and fails the
    # unit. Instead, consume all input and keep only the first match.
    for _ in $(seq 1 100); do
      watcher_pid=$(${pkgs.systemd}/bin/busctl --user list 2>/dev/null \
        | ${pkgs.gawk}/bin/awk '$1 == "org.kde.StatusNotifierWatcher" && !seen { print $2; seen=1 }')
      host_pid=$(${pkgs.systemd}/bin/busctl --user list 2>/dev/null \
        | ${pkgs.gawk}/bin/awk '/^org\.freedesktop\.StatusNotifierHost-/ && !seen { print $2; seen=1 }')
      if [[ -n "$watcher_pid" ]] && [[ "$watcher_pid" = "$host_pid" ]]; then
        exit 0
      fi
      sleep 0.1
    done

    echo "eww-start: timeout waiting for eww to claim StatusNotifierWatcher" >&2
    exit 1
  '';
in
{
  home.packages = with pkgs; [
    eww
    jq
    socat
  ];

  xdg.configFile = {
    "eww".source = config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/eww";
  };

  # --no-daemonize: otherwise eww forks away from systemd and its logs.
  systemd.user.services.eww-daemon = {
    Unit = {
      Description = "ElKowar's wacky widgets - daemon";
      Documentation = "https://github.com/elkowar/eww";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
      ConditionEnvironment = "WAYLAND_DISPLAY";
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.eww}/bin/eww --no-daemonize daemon";
      Restart = "on-failure";
      RestartSec = "1s";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # Tray clients depend on this unit, not eww-daemon, so they start only once
  # the tray works.
  systemd.user.services.eww = {
    Unit = {
      Description = "ElKowar's wacky widgets - bar window";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" "eww-daemon.service" ];
      BindsTo = [ "eww-daemon.service" ];
      ConditionEnvironment = "WAYLAND_DISPLAY";
    };
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${eww-start}";
      ExecStop = "${pkgs.eww}/bin/eww close bar";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };
}
