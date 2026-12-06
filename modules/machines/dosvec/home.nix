{ config, pkgs, lib, inputs, userConfig, ... }:

{
  imports = [
    ../../home/meta/cli.nix
    ../../home/linux/rex.nix
    inputs.rex.homeManagerModules.default
  ];

  services.gpg-agent = {
    pinentry.package = lib.mkForce pkgs.pinentry-curses;
    defaultCacheTtl = 86400;
    maxCacheTtl = 86400;
  };

  home.packages = with pkgs; [
    readline
    readline.dev
    ncurses
    ncurses.dev
  ];

  xdg.userDirs = {
    enable = true;
    createDirectories = true;
  };
}
