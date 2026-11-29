{ pkgs, systemConfig, ... }:

let
  askpass = pkgs.writeShellScriptBin "sudo-askpass" ''
    exec /usr/bin/osascript -e 'text returned of (display dialog "sudo needs your password" default answer "" with hidden answer with title "sudo" with icon caution)'
  '';

  claudeRules = pkgs.writeText "claude-managed-CLAUDE.md" ''
    # This machine: ${systemConfig.hostName} (macOS, nix-darwin)

    - For root, use `sudo -A <cmd>`, never plain `sudo`. Plain sudo fails
      without a terminal; `sudo -A` shows me a password dialog, once per call.
    - System rebuild: `sudo -A darwin-rebuild switch --flake
      ~/.dotfiles#${systemConfig.hostName}`. Home-manager needs no root:
      `home-manager switch --flake ~/.dotfiles#${systemConfig.hostName}`.
  '';
in
{
  environment.systemPackages = [ askpass ];
  environment.variables.SUDO_ASKPASS = "/run/current-system/sw/bin/sudo-askpass";

  # Claude Code reads managed rules from this path on macOS, and
  # environment.etc can only write under /etc.
  system.activationScripts.postActivation.text = ''
    /bin/mkdir -p "/Library/Application Support/ClaudeCode"
    /usr/bin/install -m 0644 ${claudeRules} "/Library/Application Support/ClaudeCode/CLAUDE.md"
  '';
}
