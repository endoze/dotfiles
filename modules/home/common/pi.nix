{ config, pkgs, lib, userConfig, ... }:

{
  programs.pi-coding-agent = {
    enable = true;

    # Fallback npm for pi's package installs; cli.nix installs nodejs only on Linux.
    extraPackages = [ pkgs.nodejs ];
  };

  # Notes for settings.json, since JSON takes no comments:
  # lastChangelogVersion = "999.0.0" hides pi's "What's New" banner for good.
  # pi-cursor is pinned by version, so `pi update --extensions` skips it; bump
  # it with `pi install npm:@rahularya01/pi-cursor@<v>`.
  #
  # Not programs.pi-coding-agent.settings: pi rewrites settings.json at
  # runtime, so it must stay a writable out-of-store file.
  home.file = lib.mkIf config.programs.pi-coding-agent.enable {
    ".pi/agent/settings.json".source =
      config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/pi/settings.json";

    # Shared with Claude Code so the rules live in one place.
    ".pi/agent/AGENTS.md".source =
      config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/claude/CLAUDE.md";

    # RTK transparently rewrites supported bash commands through its Pi extension.
    # Keep the recovery and bypass guidance in the system prompt so condensed
    # output is treated as authoritative instead of immediately rerun unfiltered.
    ".pi/agent/APPEND_SYSTEM.md".source =
      config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/pi/APPEND_SYSTEM.md";
    ".pi/agent/extensions".source =
      config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/pi/extensions";

    ".pi/agent/themes".source =
      config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/pi/themes";

    ".pi/agent/skills".source =
      config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/pi/skills";
  };
}
