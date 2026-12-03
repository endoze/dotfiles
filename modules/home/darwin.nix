{ config, pkgs, lib, ... }:

{
  imports = [
    ./darwin/attic-cache.nix
    ./darwin/nix-gc.nix
    ./darwin/ssh-agent-link.nix
    ./darwin/swiftformat.nix
  ];

  nixpkgs.config = {
    allowUnsupportedSystem = true;
    allowUnfree = true;
  };

  home.packages = [ pkgs.pinentry_mac ];

  services.gpg-agent = {
    enable = true;
    pinentry.package = pkgs.pinentry_mac;
  };
}
