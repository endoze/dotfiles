{ config, pkgs, lib, inputs, userConfig, ... }:

{
  home.packages = [
    inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  # Single files, not the directory: the rest of ~/.config/herdr is runtime
  # state. config.toml stays writable because herdr writes settings back.
  home.file.".config/herdr/agent-detection/pi.toml".source =
    config.lib.file.mkOutOfStoreSymlink
      "${userConfig.dotfilesPath}/config/herdr/agent-detection/pi.toml";

  home.file.".config/herdr/config.toml".source =
    config.lib.file.mkOutOfStoreSymlink
      "${userConfig.dotfilesPath}/config/herdr/config.toml";
}
