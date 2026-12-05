# GPU-accelerated Waydroid on NVIDIA. Replaces stock Waydroid, so keep
# virtualisation.waydroid off. Needs the open kernel modules: the closed
# module has no DMA-BUF support.
#
# State under /var/lib/waydroid is not declarative. One-time setup:
#
#   sudo waydroid init
#   sudo waydroid-nvidia-setup --refresh 120
{ inputs, pkgs, ... }:

let
  waydroid-nvidia = inputs.waydroid-nvidia-nix.packages.x86_64-linux.waydroid-nvidia-full;

  # Resume restarts the container only if suspend stopped it.
  restoreFlag = "/run/waydroid-nvidia-restore-on-resume";
in
{
  # `sudo waydroid-nvidia-setup` needs readelf and python3 on root's PATH.
  environment.systemPackages = [ pkgs.binutils pkgs.python3 ];

  services.waydroid-nvidia = {
    enable = true;

    # Avoids applying the flake's overlay system-wide for one package.
    package = waydroid-nvidia;

    refreshRate = 120;
  };

  # The stock waydroid module sets these and waydroid-nvidia doesn't; without
  # them Android has no network.
  networking.firewall.trustedInterfaces = [ "waydroid0" ];
  systemd.tmpfiles.rules = [ "d /var/lib/misc 0755 root root -" ];

  # waydroid-net.sh calls awk and getent, which its wrapper doesn't put on PATH.
  systemd.services.waydroid-container.path = [ pkgs.gawk pkgs.getent ];

  # The unit is global, so the greeter's instance would otherwise bind the
  # shared socket first and leave it stale, blocking the real user's server.
  systemd.user.services.wd-venus.unitConfig.ConditionUser = "!greeter";

  # The container and its GPU state don't survive suspend; resuming with it
  # running hangs it. The session is deliberately not restarted on resume.
  systemd.services.waydroid-nvidia-sleep = {
    description = "Stop Waydroid across suspend, restore the container on resume";
    before = [ "sleep.target" ];
    wantedBy = [ "sleep.target" ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      # A wedged container must not block suspend indefinitely.
      TimeoutStartSec = "30s";

      # As root, `session stop` can't reach the user's session bus and falls
      # back to a graceful container stop on the system bus, which is the
      # behavior wanted here.
      ExecStart = pkgs.writeShellScript "waydroid-nvidia-sleep-pre" ''
        if ${pkgs.systemd}/bin/systemctl is-active --quiet waydroid-container.service; then
          ${pkgs.coreutils}/bin/touch ${restoreFlag}
          ${waydroid-nvidia}/bin/waydroid session stop || true
          ${pkgs.systemd}/bin/systemctl stop waydroid-container.service || true
        else
          ${pkgs.coreutils}/bin/rm -f ${restoreFlag}
        fi
      '';

      # --no-block: starting a unit from inside a stopping one would otherwise
      # risk waiting on the same job queue.
      ExecStop = pkgs.writeShellScript "waydroid-nvidia-sleep-post" ''
        if [ -e ${restoreFlag} ]; then
          ${pkgs.coreutils}/bin/rm -f ${restoreFlag}
          ${pkgs.systemd}/bin/systemctl --no-block start waydroid-container.service
        fi
      '';
    };
  };
}
