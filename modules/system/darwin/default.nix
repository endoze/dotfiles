{ config, pkgs, lib, userConfig ? { }, ... }:

let
  username = userConfig.username or "work-user";
in
{
  imports = [
    ./dnsmasq.nix
    ./nix-gc.nix
    ./sudo-askpass.nix
    ../common/github-keys.nix
  ];

  # Determinate Nix manages the daemon and its config.
  nix.enable = false;

  security.pam.services.sudo_local.touchIdAuth = true;

  system.defaults = {
    controlcenter.BatteryShowPercentage = true;
    NSGlobalDomain.KeyRepeat = 2;
    NSGlobalDomain.InitialKeyRepeat = 15;
    dock.autohide = true;
    dock.orientation = "left";
    dock.magnification = false;
    dock.show-recents = false;
    dock.tilesize = 32;
    dock.mru-spaces = false;
    finder.AppleShowAllExtensions = true;
    finder.AppleShowAllFiles = true;
    finder.FXPreferredViewStyle = "icnv";
    screencapture.location = "~/Pictures/screenshots";
    LaunchServices.LSQuarantine = false;
  };

  programs.zsh.enable = true;

  nixpkgs.hostPlatform = "aarch64-darwin";
  nixpkgs.config.allowUnfree = true;

  system.stateVersion = 6;

  # Must name an existing macOS user.
  system.primaryUser = username;

  users.users.${username} = {
    name = username;
    home = userConfig.homeDirectory or "/Users/${username}";
  };
}
