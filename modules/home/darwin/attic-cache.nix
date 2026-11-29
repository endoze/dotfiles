{ config, pkgs, lib, ... }:

let
  substituterUrl = "https://cache.kahdu.org/main";
  publicKey = "main:ch1Il2WBscgvKTDg00wIqQCT/wSyqlA7lD0n2m2VkOg=";
  # Must match sops.templates."user-nix-netrc".path in modules/system/darwin/attic-cache.nix.
  netrcPath = "${config.home.homeDirectory}/.config/nix/netrc";
in
{
  # Nix ignores these unless this user is in the daemon's trusted-users.
  xdg.configFile."nix/nix.conf".text = ''
    extra-substituters = ${substituterUrl}
    extra-trusted-public-keys = ${publicKey}
    netrc-file = ${netrcPath}
  '';
}
