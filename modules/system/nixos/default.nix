{ config, pkgs, lib, userConfig, ... }:

{
  imports = [
    ./dnsmasq.nix
    ../common/github-keys.nix
  ];

  nixpkgs.config.allowUnfree = true;

  nix = {
    package = pkgs.nixVersions.stable;
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      trusted-users = [ "root" ] ++ (if userConfig ? username then [ userConfig.username ] else [ ]);
      auto-optimise-store = true;
    };

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };

  boot = {
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
      timeout = 3;
    };

    tmp.cleanOnBoot = true;

    supportedFilesystems = [ "ntfs" ];
  };

  networking = {
    networkmanager.enable = true;
  };

  time.timeZone = "America/New_York";
  i18n.defaultLocale = "en_US.UTF-8";

  services = {
    openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
        Macs = [
          "hmac-sha2-512-etm@openssh.com"
          "hmac-sha2-256-etm@openssh.com"
          "umac-128-etm@openssh.com"
          "hmac-sha2-512"
        ];
      };
    };

    sshguard = {
      enable = true;
      attack_threshold = 30;
      blocktime = 600;
      detection_time = 1800;
      whitelist = [
        "127.0.0.0/8"
        "100.64.0.0/10" # Tailscale CGNAT
        "192.168.1.0/24" # dosvec LAN
        "10.0.0.0/24" # deadmau5 LAN
      ];
    };

    printing.enable = true;

    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
  };

  users.users.${userConfig.username} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "audio" "video" ];
    shell = pkgs.fish;
    description = userConfig.fullName or "User";
  };

  programs.fish.enable = true;

  # pkexec refuses to run when $SHELL is not in /etc/shells, and Claude Code
  # sets $SHELL to home-manager's zsh.
  environment.shells = [ "/home/${userConfig.username}/.nix-profile/bin/zsh" ];

  # Shared by all hosts. Bump only after auditing the gated changes; docker.nix
  # pins live-restore for the 26.05 bump.
  system.stateVersion = "26.05";
}
