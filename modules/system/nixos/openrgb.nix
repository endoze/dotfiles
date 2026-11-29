{ config, pkgs, lib, ... }:

let
  openrgb = config.services.hardware.openrgb.package;

  # Only RAM, GPU and motherboard: an openrgb call without --device hits every
  # device (keyboards, mice), hence the bail-out on no match. Index, not name,
  # because both DIMMs of a kit share a name and --device "<name>" matches only
  # the first.
  lightsOff = pkgs.writeShellApplication {
    name = "openrgb-lights-off";
    runtimeInputs = [ openrgb pkgs.gawk ];
    text = ''
      mapfile -t devices < <(openrgb "$@" --list-detailed | awk '
        /^[0-9]+: / { idx = $1; sub(":", "", idx) }
        /^  Type: +DRAM$/ { print idx, "dram" }
        /^  Type: +GPU$/ { print idx, "gpu" }
        /^  Type: +Motherboard$/ { print idx, "motherboard" }
      ')

      if [ "''${#devices[@]}" -eq 0 ]; then
        echo "no DRAM, GPU or motherboard RGB controllers detected" >&2
        exit 1
      fi

      args=()
      for device in "''${devices[@]}"; do
        read -r idx type <<< "$device"
        case "$type" in
          dram) args+=(--device "$idx" --color 000000) ;;
          gpu) args+=(--device "$idx" --mode Off) ;;
          motherboard) args+=(--device "$idx" --mode Static --color 000000) ;;
        esac
      done
      openrgb "$@" "''${args[@]}"
    '';
  };

  lightsOffService = {
    Type = "oneshot";
    # --config must name an existing directory or openrgb exits.
    StateDirectory = "OpenRGB";
    # boot.kernelModules doesn't load i2c-dev in time here; without
    # /dev/i2c-* OpenRGB finds only HID devices.
    ExecStartPre = "${pkgs.kmod}/bin/modprobe i2c-dev";
    ExecStart = "${lib.getExe lightsOff} --noautoconnect --config /var/lib/OpenRGB";
  };

  sleepTargets = [
    "suspend.target"
    "hibernate.target"
    "hybrid-sleep.target"
    "suspend-then-hibernate.target"
  ];
in
{
  services.hardware.openrgb.enable = true;

  # The SDK server would contend with the oneshot below for the SMBus.
  systemd.services.openrgb.enable = false;

  # The controllers reset to rainbow on every power cycle.
  systemd.services.openrgb-lights-off = {
    description = "Turn off RAM, GPU and motherboard RGB lighting";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    serviceConfig = lightsOffService // { RemainAfterExit = true; };
  };

  # Suspend resets them too. Sleep targets are reached only after wake, so
  # ordering after them runs this on resume; no RemainAfterExit, so it re-runs
  # on every resume.
  systemd.services.openrgb-lights-off-resume = {
    description = "Turn off RAM, GPU and motherboard RGB lighting after resume";
    wantedBy = sleepTargets;
    after = sleepTargets;
    serviceConfig = lightsOffService;
  };
}
