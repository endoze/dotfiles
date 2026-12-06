{ config, pkgs, lib, ... }:

{
  # openldap test017-syncreplication-refresh fails deterministically on this
  # nixpkgs revision; pulled in transitively by lutris.
  nixpkgs.overlays = [
    (final: prev: {
      openldap = prev.openldap.overrideAttrs (_: { doCheck = false; });

      # Discord swaps its tray icon for voice and unread states. Pin every
      # state to the plain logo.
      discord = prev.discord.override {
        unwrappedDiscord = prev.discord.passthru.unwrappedDiscord.overrideAttrs (old: {
          postInstall = (old.postInstall or "") + ''
            dir=$out/opt/Discord/modules/discord_desktop_core/app/images/systemtray/linux
            for f in "$dir"/tray-*.png; do
              cp --remove-destination "$dir/tray.png" "$f"
            done
          '';
        });
      };
    })
  ];

  imports = [
    ../common/firefox.nix
    ../common/ghostty.nix
    ../linux/dconf.nix
    ../linux/gnome-keyring.nix
    ../linux/hyprland.nix
    ../linux/kitty.nix
    ../linux/shirase.nix
    ../linux/tokyonight-gtk-theme.nix
    ../linux/tokyonight-icon-theme.nix
    ../linux/ironbar.nix
    ../linux/awww.nix
    ../linux/wallpaper-picker.nix
    ../linux/cliphist.nix
    ../linux/nm-applet.nix
    ../linux/photogimp.nix
    ../linux/chromium.nix
    ../linux/hypridle.nix
    ../linux/fontconfig.nix
    ../linux/qt.nix
  ];

  home.packages = with pkgs; [
    nerd-fonts.inconsolata-go
    nerd-fonts.jetbrains-mono
    monaspace
    ghostty
    gimp
    libnotify
    montserrat
    mpv
    networkmanagerapplet
    playerctl
    slurp
    wf-recorder
    wtype
    xdg-utils
    youtube-tui
    pear-desktop
    quickemu
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
    quickgui
    lutris
    r2modman
    discord
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isAarch64 [
    vesktop
  ];

  gtk = {
    enable = true;
    gtk3.extraConfig.gtk-decoration-layout = "menu:";
    gtk3.extraConfig.gtk-overlay-scrolling = false;
    gtk4.extraConfig.gtk-decoration-layout = "menu:";
    gtk4.extraConfig.gtk-overlay-scrolling = false;

    gtk3.extraCss = ''
      scrollbar slider {
        min-width: 10px;
        min-height: 10px;
      }
    '';

    gtk4.extraCss = ''
      scrollbar > range > trough > slider,
      scrollbar.overlay-indicator:not(.dragging):not(.hovering) > range > trough > slider {
        min-width: 10px;
        min-height: 10px;
      }
    '';

    cursorTheme = {
      name = "WhiteSur-cursors";
      package = pkgs.whitesur-cursors;
      size = 24;
    };

    font = {
      name = "Inter";
      package = pkgs.inter;
      size = 11;
    };

    iconTheme = {
      name = "WhiteSur-dark";
      # WhiteSur's 1px panel icons vanish on the transparent bar. Every
      # non-symbolic copy is replaced because GTK may pick apps/scalable over
      # status/22. WhiteSur-dark's size dirs are symlinks (hence find -L), and
      # --remove-destination keeps cp from writing through into shared targets.
      package = (pkgs.whitesur-icon-theme.override { boldPanelIcons = true; }).overrideAttrs (old: {
        postInstall = (old.postInstall or "") + ''
          replace() {
            find -L $out/share/icons/WhiteSur-dark -name "$1.svg" -not -path '*/symbolic/*' \
              -exec cp --remove-destination ${../linux/tray-icons}/$2.svg {} \;
          }
          replace blueman-tray bluetooth
          replace blueman-active bluetooth-connect
          replace blueman-disabled bluetooth-off
          replace nm-device-wired ethernet
          replace nm-no-connection ethernet-off
          replace nm-signal-00 wifi-strength-outline
          replace nm-signal-25 wifi-strength-1
          replace nm-signal-50 wifi-strength-2
          replace nm-signal-75 wifi-strength-3
          replace nm-signal-100 wifi-strength-4
          replace nm-signal-00-secure wifi-strength-lock-outline
          replace nm-signal-25-secure wifi-strength-1-lock
          replace nm-signal-50-secure wifi-strength-2-lock
          replace nm-signal-75-secure wifi-strength-3-lock
          replace nm-signal-100-secure wifi-strength-4-lock

          # WhiteSur-dark shares the light variant's icon cache, which lists
          # this icon, but never ships the file. GTK4 trusts the cache and
          # draws a broken icon (linkvm's tray item).
          cp $out/share/icons/WhiteSur/devices/symbolic/input-keyboard-symbolic.svg \
            $out/share/icons/WhiteSur-dark/devices/symbolic/
        '';
      });
    };

    theme = {
      name = "WhiteSur-Dark";
      package = pkgs.whitesur-gtk-theme;
    };

    gtk4.theme = config.gtk.theme;
  };

  xdg.userDirs = {
    templates = null;
    publicShare = null;
  };
}
