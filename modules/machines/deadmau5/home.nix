{ config, pkgs, lib, inputs, userConfig, ... }:

{
  nixpkgs.config.allowInsecurePredicate = pkg:
    builtins.elem (lib.getName pkg) [ "ventoy-gtk3" ];

  imports = [
    ../../home/meta/cli.nix
    ../../home/meta/gui-linux.nix
    ../../home/linux/walker.nix
    ../../home/linux/llm-lab.nix
    ../../home/linux/rex.nix
    ../../home/linux/rex-rune.nix
    inputs.rex.homeManagerModules.default
    inputs.walker.homeManagerModules.default
  ];

  home.packages = with pkgs; [
    file
    ollama-cuda
    vmtouch
    rmpc
    slack
    # Not pkgs.chiaki: that original is dormant and lacks PSN remote connection.
    chiaki-ng
    remmina
    freerdp
    (retroarch.withCores (cores: with cores; [
      genesis-plus-gx
      snes9x
      beetle-psx-hw
    ]))
    ventoy-full-gtk
    # Skips upstream's clippy, test, and smoke-test pass, which roughly
    # doubles the build.
    (inputs.rex-rune.packages.${pkgs.stdenv.hostPlatform.system}.rex-rune.overrideAttrs {
      doCheck = false;
    })
    (inputs.claude-desktop.packages.${pkgs.stdenv.hostPlatform.system}.claude-desktop.override {
      nodePackages = { inherit (pkgs) asar; };
    })
  ];

  # Chromium renders at 1x and Hyprland stretches it by the monitor's 1.33;
  # 1.32 x 1.33 lands on Firefox's 1.75.
  programs.chromium.commandLineArgs = [ "--force-device-scale-factor=1.32" ];

  systemd.user.services.tailscale-systray = {
    Unit = {
      Description = "Tailscale tray icon";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" "eww.service" "ironbar.service" ];
      # Wants, not Requires: a bar restart must not cascade-stop the applet.
      Wants = [ "eww.service" "ironbar.service" ];
      ConditionEnvironment = "WAYLAND_DISPLAY";
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.tailscale}/bin/tailscale systray";
      Restart = "on-failure";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  systemd.user.services.firefox-preload = {
    Unit = {
      Description = "Preload Firefox into memory";
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.vmtouch}/bin/vmtouch -tf ${pkgs.firefox}/lib/firefox";
      RemainAfterExit = true;
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  systemd.user.services.discord-preload = {
    Unit = {
      Description = "Preload Discord into memory";
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.vmtouch}/bin/vmtouch -tf ${pkgs.discord.passthru.unwrappedDiscord}/opt/Discord";
      RemainAfterExit = true;
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  systemd.user.services.steam-preload = {
    Unit = {
      Description = "Preload Steam into memory";
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${pkgs.vmtouch}/bin/vmtouch -tf ${config.home.homeDirectory}/.local/share/Steam/ubuntu12_64 ${config.home.homeDirectory}/.local/share/Steam/linux64";
      RemainAfterExit = true;
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # steamwebhelper leaks to tens of GB (steam-for-linux #10180, #5513, #12323)
  # and, sharing Hyprland's cgroup, takes the session down with it. The watcher
  # moves it into this unit's capped cgroup so the OOM kill stays inside.
  # Normal use is 1-3G.
  systemd.user.services.steamwebhelper-cage = {
    Unit = {
      Description = "Cage the steamwebhelper CEF memory leak in a capped cgroup";
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "simple";
      MemoryAccounting = true;
      MemoryMax = "8G";
      MemorySwapMax = "0";
      KillMode = "process"; # restart/stop kills only the watcher, not the caged procs
      Restart = "always";
      RestartSec = 3;
      ExecStart = "${pkgs.writeShellApplication {
        name = "steamwebhelper-cage";
        runtimeInputs = [ pkgs.coreutils ];
        text = ''
          line=$(cat /proc/self/cgroup)
          cage="/sys/fs/cgroup''${line#0::}"
          while :; do
            for link in /proc/[0-9]*/exe; do
              tgt=$(readlink "$link" 2>/dev/null) || continue
              case "$tgt" in
                */steamwebhelper)
                  pid=$(basename "$(dirname "$link")")
                  case "$(cat "/proc/$pid/cgroup" 2>/dev/null || true)" in
                    *steamwebhelper-cage*) : ;;
                    *) echo "$pid" > "$cage/cgroup.procs" 2>/dev/null || true ;;
                  esac
                  ;;
              esac
            done
            sleep 2
          done
        '';
      }}/bin/steamwebhelper-cage";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # No Install section: started by hand with systemctl --user start ollama.
  systemd.user.services.ollama = {
    Unit = {
      Description = "Ollama LLM server";
    };
    Service = {
      Type = "simple";
      Environment = [
        "OLLAMA_HOST=0.0.0.0"
        "OLLAMA_FLASH_ATTENTION=1"
        "OLLAMA_KV_CACHE_TYPE=q8_0"
        "OLLAMA_KEEP_ALIVE=10m"
      ];
      ExecStart = "${pkgs.ollama-cuda}/bin/ollama serve";
      Restart = "on-failure";
      RestartSec = "5";
    };
  };

  services.mpd = {
    enable = true;
    musicDirectory = "${config.home.homeDirectory}/Music";
    extraConfig = ''
      audio_output {
        type "pipewire"
        name "PipeWire Sound Server"
      }
    '';
  };

  xdg.userDirs = {
    enable = true;
    createDirectories = true;
  };
}
