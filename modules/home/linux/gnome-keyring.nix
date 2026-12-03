{ pkgs, ... }:

{
  home.sessionVariables = {
    SSH_AUTH_SOCK = "/run/user/1000/gcr/ssh";
  };

  # Workaround: the daemon PAM starts at login exits after 120 seconds unless
  # a `--start` call completes its setup. The XDG autostart entry that makes
  # that call is disabled along with every other autostart unit.
  systemd.user.services.gnome-keyring-init = {
    Unit = {
      Description = "Complete setup of the PAM-started gnome-keyring daemon";
      Documentation = "https://gitlab.gnome.org/GNOME/gnome-keyring";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "/run/wrappers/bin/gnome-keyring-daemon --start --components=secrets";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };
}
