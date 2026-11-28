# m3-nix - home-manager configuration
{ config, pkgs, lib, inputs, userConfig, ... }:

{
  imports = [
    ../../home/meta/cli.nix
    ../../home/meta/gui-linux.nix
    ../../home/linux/walker.nix
    inputs.walker.homeManagerModules.default
  ];

  # No sops age key on this machine yet.
  disabledModules = [
    ../../home/common/weechat.nix
  ];

  home.packages = with pkgs; [
    file
    rmpc
  ];
}
