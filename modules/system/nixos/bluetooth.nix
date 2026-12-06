{ pkgs, lib, ... }:

{
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;

  # The ExecStart reset is needed because blueman's unit already sets one and
  # systemd rejects two for non-oneshot services. Upstream has no
  # graphical-session ordering, and PartOf alone never starts the unit, hence
  # wantedBy.
  systemd.user.services.blueman-applet = {
    after = [ "graphical-session.target" "eww.service" "ironbar.service" ];
    # Not requires: a bar restart would cascade-stop the applet.
    wants = [ "eww.service" "ironbar.service" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig.ExecStart = lib.mkForce [
      ""
      "${pkgs.blueman}/bin/blueman-applet"
    ];
  };
}
