{ config, pkgs, lib, userConfig, ... }:

{
  home.packages = with pkgs; [
    mise
  ];

  xdg.configFile."mise".source = config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/mise";
}
