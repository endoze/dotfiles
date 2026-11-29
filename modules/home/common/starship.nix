{ config, pkgs, lib, sourceRoot, ... }:

{
  home.packages = with pkgs; [
    starship
    # Used by [custom.jj] in starship.toml; far faster than shelling out to jj.
    jj-starship
  ];

  xdg.configFile = {
    "starship.toml".source = "${sourceRoot}/config/starship.toml";
  };
}
