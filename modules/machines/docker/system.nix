{ pkgs, lib, userConfig, ... }:

# Creates the user in a Docker build, where NixOS activation can't run.

let
  username = userConfig.username;
  homeDirectory = userConfig.homeDirectory;
  uid = "1000";
  gid = "100"; # users group
  shell = "${pkgs.fish}/bin/fish";
in
{
  userSetupScript = pkgs.writeShellScriptBin "setup-user" ''
    set -e

    if ! getent group ${username} >/dev/null 2>&1; then
      echo "${username}:x:${uid}:" >> /etc/group
    fi

    if ! getent passwd ${username} >/dev/null 2>&1; then
      echo "${username}:x:${uid}:${gid}:${username}:${homeDirectory}:${shell}" >> /etc/passwd
      echo "${username}:!:1::::::" >> /etc/shadow 2>/dev/null || true
    fi

    mkdir -p ${homeDirectory}
    chown ${uid}:${gid} ${homeDirectory}

    mkdir -p /nix/var/nix/profiles/per-user/${username}
    chown ${uid}:${gid} /nix/var/nix/profiles/per-user/${username}
  '';

  inherit username homeDirectory uid gid shell;
}
