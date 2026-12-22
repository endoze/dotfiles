{ config, pkgs, lib, inputs, userConfig, ... }:

{
  imports = [
    ../../home/meta/cli.nix
    ../../home/meta/gui-linux.nix
    ../../home/linux/walker.nix
    ../../home/linux/rex.nix
    ../../home/linux/rex-rune.nix
    inputs.rex.homeManagerModules.default
    inputs.walker.homeManagerModules.default
  ];

  # No sops age key on this machine yet.
  disabledModules = [
    ../../home/common/weechat.nix
  ];

  home.packages = with pkgs; [
    file
    rmpc
    # Skips upstream's clippy, test, and smoke-test pass, which roughly
    # doubles the build.
    (inputs.rex-rune.packages.${pkgs.stdenv.hostPlatform.system}.rex-rune.overrideAttrs {
      doCheck = false;
    })
  ];
}
