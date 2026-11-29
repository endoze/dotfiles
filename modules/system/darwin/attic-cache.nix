{ config, pkgs, lib, userConfig, ... }:

let
  serverName = "dosvec";
  endpoint = "https://cache.kahdu.org/";
  substituterUrl = "https://cache.kahdu.org/main";
  publicKey = "main:ch1Il2WBscgvKTDg00wIqQCT/wSyqlA7lD0n2m2VkOg=";
  cacheHost = "cache.kahdu.org";
  netrcPath = "/etc/nix/netrc";
  rootAtticConfigPath = "/var/root/.config/attic/config.toml";
  fifoPath = "/var/run/attic-push.fifo";

  # One `attic push` per build caused 404/502 storms on the server, so the
  # hook only queues paths on a FIFO for a single serial pusher. `|| true`
  # keeps a dead pusher from failing builds.
  postBuildHook = pkgs.writeShellScript "attic-post-build-hook" ''
    set -eu
    [ -z "''${OUT_PATHS:-}" ] && exit 0
    for p in $OUT_PATHS; do
      printf '%s\n' "$p"
    done >> ${fifoPath} 2>/dev/null || true
    exit 0
  '';
  postBuildHookPath = "/etc/attic/post-build-hook.sh";
in
{
  environment.systemPackages = [ pkgs.attic-client ];

  # Stable path, so the nix.custom.conf line survives hook store-hash changes.
  environment.etc."attic/post-build-hook.sh".source = postBuildHook;

  sops.templates."nix-netrc" = {
    path = netrcPath;
    content = ''
      machine ${cacheHost}
      login attic
      password ${config.sops.placeholder."attic-admin-key"}
    '';
  };

  # User-readable copy for user-context nix commands; the daemon's copy above
  # is root-only.
  sops.templates."user-nix-netrc" = {
    path = "${userConfig.homeDirectory}/.config/nix/netrc";
    owner = userConfig.username;
    mode = "0400";
    content = ''
      machine ${cacheHost}
      login attic
      password ${config.sops.placeholder."attic-admin-key"}
    '';
  };

  sops.templates."attic-config.toml" = {
    path = "${userConfig.homeDirectory}/.config/attic/config.toml";
    owner = userConfig.username;
    mode = "0400";
    content = ''
      default-server = "${serverName}"

      [servers.${serverName}]
      endpoint = "${endpoint}"
      token = "${config.sops.placeholder."attic-admin-key"}"
    '';
  };

  sops.templates."attic-config-root.toml" = {
    path = rootAtticConfigPath;
    owner = "root";
    mode = "0400";
    content = ''
      default-server = "${serverName}"

      [servers.${serverName}]
      endpoint = "${endpoint}"
      token = "${config.sops.placeholder."attic-admin-key"}"
    '';
  };

  # nix.enable is off for Determinate Nix, so nix.settings is a no-op here:
  # the daemon is configured through files Determinate reads instead. The
  # post-build-hook replaces `attic watch-store`, because FSEvents misses
  # /nix/store changes on macOS.
  environment.etc."determinate/config.json".text = builtins.toJSON {
    authentication.additionalNetrcSources = [ netrcPath ];
  };

  system.activationScripts.postActivation.text = ''
    customConf=/etc/nix/nix.custom.conf
    changed=0
    ensure_line() {
      local line="$1"
      if ! /usr/bin/grep -qxF "$line" "$customConf" 2>/dev/null; then
        printf '%s\n' "$line" >> "$customConf"
        changed=1
      fi
    }
    ensure_line "extra-substituters = ${substituterUrl}"
    ensure_line "extra-trusted-public-keys = ${publicKey}"
    ensure_line "post-build-hook = ${postBuildHookPath}"
    if [ "$changed" -eq 1 ]; then
      /bin/launchctl kickstart -k system/systems.determinate.nix-daemon || true
    fi

    # /var/run is cleared on reboot. Recreate the FIFO every time and restart
    # the pusher so it never holds a stale inode.
    /bin/rm -f ${fifoPath}
    /usr/bin/mkfifo -m 0600 ${fifoPath}
    /usr/sbin/chown root:wheel ${fifoPath}
    /bin/launchctl kickstart -k system/org.kahdu.attic-push-stdin || true
  '';

  # `exec 3<>` holds a writer open on the FIFO, so `attic push --stdin` never
  # sees EOF between builds and KeepAlive doesn't flap.
  launchd.daemons.attic-push-stdin = {
    serviceConfig = {
      Label = "org.kahdu.attic-push-stdin";
      ProgramArguments = [
        "/bin/sh" "-c"
        "exec 3<>${fifoPath}; exec ${pkgs.attic-client}/bin/attic push ${serverName}:main --stdin <&3"
      ];
      EnvironmentVariables = {
        HOME = "/var/root";
      };
      KeepAlive = true;
      RunAtLoad = true;
      StandardOutPath = "/var/log/attic-push.log";
      StandardErrorPath = "/var/log/attic-push.log";
    };
  };

  # Rotate at 1 MB, keep 5 gzipped. N: no signal needed, launchd reopens the
  # log on the next write.
  environment.etc."newsyslog.d/attic-push.conf".text = ''
    /var/log/attic-push.log    root:wheel    644  5    1024  *     ZN
  '';
}
