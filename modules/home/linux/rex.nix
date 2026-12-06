/**
  Rex terminal multiplexer: the `rex` command, its terminfo entry, and a
  personal server as the `rex` systemd user service, reachable on the
  tailnet at `https://<hostname>-rex.<tailnet>.ts.net`. Needs the Rex flake's
  home-manager module imported alongside it. The server's `init.lua` is
  `config/rex/init.lua`, shared with workmac.
*/
{ config, userConfig, systemConfig, ... }:

let
  rexPackage = config.programs.rex.package;
in
{
  services.rex = {
    enable = true;
    tailscale = {
      enable = true;
      hostname = "${systemConfig.hostName}-rex";
    };
  };

  xdg.configFile."rex/init.lua".source =
    config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/rex/init.lua";

  # The module adds its ssh guard only through programs.ssh, which would take
  # over ~/.ssh/config. The same two Includes go in the snippet from
  # common/ssh.nix, account guard first, as the module orders them.
  programs.rex.sshGuard = false;
  home.file.".ssh/config.d/home-manager.conf".text = ''
    Include ${config.home.homeDirectory}/.config/rex/ssh_config
    Include ${rexPackage}/share/rex/ssh_config.d/50-rex.conf
  '';
}
