{ config, pkgs, lib, userConfig, ... }:

{
  virtualisation.docker = {
    enable = true;
    enableOnBoot = true;
    autoPrune = {
      enable = true;
      dates = "weekly";
    };

    # stateVersion >= 24.11 defaults this to false; pinned so containers
    # keep surviving daemon restarts.
    daemon.settings.live-restore = true;
  };

  networking.firewall.trustedInterfaces = [ "docker0" ];

  users.users.${userConfig.username}.extraGroups = [ "docker" ];

  environment.systemPackages = with pkgs; [
    docker-compose
  ];
}
