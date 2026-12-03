# Pins ssh to macOS's system agent through a fixed socket path. Terminal
# multiplexers such as herdr replace SSH_AUTH_SOCK with a forwarded agent
# that disappears when no client is attached. Relies on common/ssh.nix to
# include the managed snippet from ~/.ssh/config.
{ ... }:

{
  # Links launchd's per-login agent socket (SSH_AUTH_SOCK, a path under
  # /var/run) to ~/.ssh/agent.sock at login.
  launchd.agents.ssh-agent-link = {
    enable = true;
    config = {
      ProgramArguments = [
        "/bin/sh"
        "-c"
        ''/bin/ln -sfn "$SSH_AUTH_SOCK" "$HOME/.ssh/agent.sock"''
      ];
      RunAtLoad = true;
    };
  };

  home.file.".ssh/config.d/home-manager.conf".text = ''
    IdentityAgent ~/.ssh/agent.sock
  '';
}
