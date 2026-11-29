{ config, pkgs, lib, ... }:

{
  services.tailscale = {
    enable = true;

    useRoutingFeatures = lib.mkDefault "client";

    openFirewall = true;
  };

  environment.systemPackages = with pkgs; [
    tailscale
  ];

  systemd.services.tailscaled = {
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
  };
}
