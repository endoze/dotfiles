{ config, pkgs, lib, ... }:

{
  imports = [
    ./darwin/attic-cache.nix
    ./darwin/ncmsize.nix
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

  # gpg-agent --supervised needs systemd socket activation, so under launchd
  # it exits 2 and respawns forever. gpg autostarts the agent on demand.
  launchd.agents.gpg-agent.enable = lib.mkForce false;
}
