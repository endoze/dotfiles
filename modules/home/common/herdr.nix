{ config, pkgs, lib, inputs, userConfig, ... }:

let
  cfg = config.herdr.serverApp;
  herdrPkg = inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default;
  enabled = cfg.codesignIdentity != null && pkgs.stdenv.hostPlatform.isDarwin;
  appName = "HerdrServer.app";
  appPath = "${config.home.homeDirectory}/Applications/${appName}";

  # Compiled rather than a script: a script launcher cannot carry the
  # bundle's code signature, so macOS would not attribute the server to it.
  launcher = pkgs.writeText "herdr-server-launcher.c" ''
    #include <fcntl.h>
    #include <stdio.h>
    #include <stdlib.h>
    #include <unistd.h>

    #define HERDR_BIN "${herdrPkg}/bin/herdr"

    int main(int argc, char **argv) {
        const char *home = getenv("HOME");
        char logpath[1024];
        snprintf(logpath, sizeof logpath, "%s/Library/Logs/herdr-server.log", home ? home : "/tmp");
        int log = open(logpath, O_WRONLY | O_CREAT | O_APPEND, 0644);
        if (log >= 0) {
            dup2(log, STDOUT_FILENO);
            dup2(log, STDERR_FILENO);
        }

        char *args[256];
        int n = 0;
        args[n++] = "herdr";
        if (argc == 1) {
            args[n++] = "server";
        } else {
            for (int i = 1; i < argc && n < 255; i++) args[n++] = argv[i];
        }
        args[n] = NULL;
        execv(HERDR_BIN, args);
        perror("HerdrServer: exec " HERDR_BIN);
        return 1;
    }
  '';

  infoPlist = pkgs.writeText "HerdrServer-Info.plist" ''
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
      <key>CFBundleIdentifier</key>
      <string>local.endoze.herdr-server</string>
      <key>CFBundleName</key>
      <string>HerdrServer</string>
      <key>CFBundleDisplayName</key>
      <string>Herdr Server</string>
      <key>CFBundleExecutable</key>
      <string>HerdrServer</string>
      <key>CFBundlePackageType</key>
      <string>APPL</string>
      <key>CFBundleInfoDictionaryVersion</key>
      <string>6.0</string>
      <key>CFBundleShortVersionString</key>
      <string>${herdrPkg.version or "1.0"}</string>
      <key>CFBundleVersion</key>
      <string>${herdrPkg.version or "1"}</string>
      <key>LSMinimumSystemVersion</key>
      <string>13.0</string>
      <key>LSUIElement</key>
      <true/>
      <key>NSLocalNetworkUsageDescription</key>
      <string>Herdr Server runs terminal workspaces that connect to hosts on your local network.</string>
    </dict>
    </plist>
  '';

  serverApp = pkgs.runCommandCC "herdr-server-app" { } ''
    contents=$out/Applications/${appName}/Contents
    mkdir -p $contents/MacOS
    $CC -O2 -o $contents/MacOS/HerdrServer ${launcher}
    cp ${infoPlist} $contents/Info.plist
    printf 'APPL????' > $contents/PkgInfo
  '';

  # Starts the server through LaunchServices before a plain `herdr` would
  # start one itself as a launchd job, which macOS gives no app identity.
  wrapper = pkgs.writeShellScriptBin "herdr" ''
    real=${herdrPkg}/bin/herdr
    if [ "$#" -eq 0 ] && [ -z "''${HERDR_ENV:-}" ] && [ -z "''${HERDR_SESSION:-}" ] \
      && [ -z "''${HERDR_SOCKET_PATH:-}" ] && [ -z "''${HERDR_CLIENT_SOCKET_PATH:-}" ] \
      && [ -z "''${SSH_CONNECTION:-}" ] && [ -d ${lib.escapeShellArg appPath} ]; then
      sock="''${XDG_CONFIG_HOME:-$HOME/.config}/herdr/herdr-client.sock"
      up() { /usr/bin/nc -U -w 1 "$sock" </dev/null >/dev/null 2>&1; }
      if ! up; then
        if /usr/bin/open -g -a ${lib.escapeShellArg appPath}; then
          for ((i = 0; i < 50; i++)); do
            up && break
            /bin/sleep 0.1
          done
        fi
        up || echo "herdr: ${appName} did not start a server; herdr will start its own" >&2
      fi
    fi
    exec "$real" "$@"
  '';
in
{
  options.herdr.serverApp.codesignIdentity = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = "Apple Development: Jane Doe (ABCDE12345)";
    description = ''
      macOS code-signing identity for ~/Applications/${appName}, an app
      bundle that runs `herdr server`. When set, a plain `herdr` starts the
      server through that app, so macOS attributes pane processes to it and
      grants given to it (Developer Tools, Local Network) apply in panes.
    '';
  };

  config = {
    home.packages = [ (if enabled then wrapper else herdrPkg) ];

    # Re-sign only when the bundle's store path changes (a herdr upgrade), so
    # other switches leave it alone. Grants survive a re-sign because they
    # bind to the certificate. A failed codesign (locked keychain, missing
    # identity) warns and keeps the previous bundle rather than failing
    # activation.
    home.activation.herdrServerApp = lib.mkIf enabled (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        herdrAppSrc=${serverApp}/Applications/${appName}
        herdrAppDst=${lib.escapeShellArg appPath}
        herdrAppStamp="$HOME/.local/state/herdr/server-app-source"
        if [[ "$(cat "$herdrAppStamp" 2>/dev/null)" != "$herdrAppSrc" || ! -d "$herdrAppDst" ]]; then
          herdrAppTmp="$HOME/Applications/.herdr-server-app.new"
          run rm -rf "$herdrAppTmp"
          run mkdir -p "$herdrAppTmp" "$(dirname "$herdrAppStamp")"
          run cp -R "$herdrAppSrc" "$herdrAppTmp/"
          run chmod -R u+w "$herdrAppTmp"
          if run /usr/bin/codesign -f -s ${lib.escapeShellArg cfg.codesignIdentity} "$herdrAppTmp/${appName}"; then
            run rm -rf "$herdrAppDst"
            run mv "$herdrAppTmp/${appName}" "$herdrAppDst"
            [[ -v DRY_RUN ]] || printf '%s\n' "$herdrAppSrc" > "$herdrAppStamp"
          else
            warnEcho "herdr: codesign of ${appName} failed, keeping the previous bundle if any. Unlock the login keychain and switch again."
          fi
          run rm -rf "$herdrAppTmp"
        fi
      ''
    );

    # Single files, not the directory: the rest of ~/.config/herdr is runtime
    # state. config.toml stays writable because herdr writes settings back.
    home.file.".config/herdr/agent-detection/pi.toml".source =
      config.lib.file.mkOutOfStoreSymlink
        "${userConfig.dotfilesPath}/config/herdr/agent-detection/pi.toml";

    home.file.".config/herdr/config.toml".source =
      config.lib.file.mkOutOfStoreSymlink
        "${userConfig.dotfilesPath}/config/herdr/config.toml";
  };
}
