# m3-omarchy - home-manager configuration (standalone, on Arch/Omarchy)
#
# CLI only: GUI apps and the desktop come from pacman, because Nix's Mesa
# cannot drive the M3 GPU and anything graphical from Nix would render on the CPU.
{ config, pkgs, lib, userConfig, ... }:

{
  imports = [
    ../../home/meta/cli.nix
  ];

  # No sops age key on this machine yet.
  disabledModules = [
    ../../home/common/weechat.nix
  ];

  # Not NixOS: let home-manager set up the Nix profile environment itself.
  targets.genericLinux.enable = true;

  # SSH keys are served by gpg-agent here (no gnome-keyring SSH agent).
  services.gpg-agent.enableSshSupport = lib.mkForce true;

  xdg.userDirs = {
    enable = true;
    createDirectories = true;
  };
}
