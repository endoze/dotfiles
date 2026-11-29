{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    ../nixos/bluetooth.nix
    ../nixos/docker.nix
    ../nixos/hyprland.nix
    ../nixos/steam.nix
    ../nixos/tailscale.nix
    ../nixos/chromium.nix
    ../nixos/nix-ld.nix
  ];

  # Inter: the monban greeter runs before login and sees only system fonts.
  # corefonts: Steam's CEF can't resolve fontconfig aliases and renders blank
  # labels without a font literally named Arial.
  fonts.packages = [
    pkgs.inter
    pkgs.corefonts
  ];

  environment.systemPackages = with pkgs; [
    (pkgs.wrapFirefox (pkgs.firefox-unwrapped.override { withPipewire = true; }) { })
    cliphist
    adwaita-icon-theme
    file-roller
    gvfs
    kdePackages.gwenview
    awww
    mpvpaper
    hyprshot
    kitty
    nautilus
    nwg-look
    obs-studio
    sushi
    wl-clipboard
    crosspipe
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
    slack
    protontricks
  ];

  programs = {
    appimage = {
      enable = true;
      binfmt = true;
    };

    gamescope = {
      enable = true;
      capSysNice = true;
    };

    xfconf.enable = true;
  };

  xdg = {
    portal = {
      enable = true;
      extraPortals = with pkgs; [
        # No xdg-desktop-portal-wlr: it claims the same screencast interfaces
        # as the hyprland portal and Discord/Chrome/OBS pick the wrong one.
        xdg-desktop-portal-gtk
      ];
      config.common.default = "*";
      config.hyprland = {
        default = [ "hyprland" "gtk" ];
      };
    };
  };

  services.flatpak.enable = true;
  services.udisks2.enable = true;
}
