# m3-nix - MacBook Pro 16" M3 Max (J516C) on Aurora NixOS
{ config, pkgs, lib, userConfig, sourceRoot, ... }:

let
  palmGuardSrc = pkgs.fetchFromGitHub {
    owner = "jflam";
    repo = "palm_guard";
    rev = "113506ca99073ef501ca12ebc652dd5e9ef589a3";
    hash = "sha256-wMmeTuMViE+MLuj5/m0GoB5D9RV6TczGBl9Y4W0LIis=";
  };
  palmGuard = pkgs.writeShellScriptBin "palm-guard" ''
    exec ${pkgs.python3}/bin/python3 -I ${palmGuardSrc}/palm-guard "$@"
  '';
in
{
  imports = [
    ../../system/meta/cli-nixos.nix
    ../../system/meta/gui-nixos.nix
    ../../system/nixos/attic-cache.nix
    ../../system/nixos/console.nix
  ];

  # x86-only, and no Google browser on this machine.
  disabledModules = [
    ../../system/nixos/steam.nix
    ../../system/nixos/chromium.nix
  ];

  # Installer-provisioned disk layout (from the Aurora image's machine.nix).
  aurora.desktop = "minimal";
  aurora.imageLayout = lib.mkForce {
    rootUUID = "3e38403c-c023-5cd8-ad8a-2b5201ea9a1e";
    bootUUID = "8fa8c04c-7c24-55db-bbf5-5b077e43a6a5";
    efiUUID = "1F0F-7CA6";
  };
  # The text first-boot wizard already rekeyed the disk to the owner's password.
  aurora.firstboot.passwordHooks = false;
  # Aurora leaves sshd stopped at boot and port 22 closed.
  aurora.openssh.startAtBoot = true;
  services.openssh.openFirewall = true;

  # Aurora boots through GRUB on its own ESP; the shared systemd-boot default
  # does not apply here.
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

  # The firmware check is a boot-time oneshot. Staying active after it exits
  # keeps switch-to-configuration from running it again on every rebuild.
  systemd.services.aurora-wifi-firmware.serviceConfig.RemainAfterExit = true;

  boot.kernelParams = [
    # The stub's GPU firmware build (TEXT 125f0497) is not pinned for J516C yet
    # (aurora-silicon/linux G15 identity list); admit it until it is.
    # Aurora's kernel names the GPU module "aurora" (Omarchy's names it "asahi").
    "aurora.g15_accept_text_prefix=0x125f0497c7904fde"
    # The G15 GPU driver waits for the native display, so apple_t6031_display
    # must stay enabled. fbcon is black on it; kmscon draws tty2-6 instead.
    "fbcon=nodefer"
  ];

  # appledrm takes the panel in the initrd, where fbcon is black. Aurora draws
  # the disk unlock prompt with Plymouth there, but "minimal" turns it off.
  boot.plymouth.enable = true;

  # The G15 GPU has OpenGL but no Vulkan. The display (apple-drm) and GPU are
  # separate devices with no pairing wlroots can find, so cage is told both.
  programs.monban.greeterEnvironment = lib.mkForce {
    WLR_RENDERER = "gles2";
    WLR_DRM_DEVICES = "/dev/dri/by-path/platform-display-subsystem-card";
    WLR_RENDER_DRM_DEVICE = "/dev/dri/by-path/platform-40a400000.gpu-render";
    GSK_RENDERER = "ngl";
  };

  sops = {
    # /home is its own subvolume here and is not mounted yet when secrets
    # are set up in the initrd, so the key lives on the root filesystem.
    age.keyFile = "/var/lib/sops-nix/key.txt";
    defaultSopsFile = sourceRoot + "/secrets/shared.enc.yaml";
    secrets."attic-admin-key" = { };
  };

  networking.hostName = "m3-nix";
  # GitHub Pages rate-limits the Aurora binary cache per IPv6 address; pinning
  # its IPv4 addresses keeps substitution working when IPv6 is blocked.
  networking.hosts = {
    "185.199.108.153" = [ "aurorasilicon.org" ];
    "185.199.109.153" = [ "aurorasilicon.org" ];
    "185.199.110.153" = [ "aurorasilicon.org" ];
    "185.199.111.153" = [ "aurorasilicon.org" ];
  };
  systemd.services.NetworkManager-wait-online.enable = false;

  services.dnsmasq-resolver.enable = true;
  services.dnsmasq.settings = {
    no-resolv = true;
    server = [ "1.1.1.1" "1.0.0.1" ];
  };
  services.resolved.settings.Resolve.Domains = lib.mkForce "~.";

  services.keyd = {
    enable = true;
    keyboards.default = {
      ids = [ "*" ];
      settings.main.capslock = "overload(control, esc)";
    };
  };

  # keyd re-emits the built-in keyboard through a virtual device; mark it
  # internal so libinput pairs it with the touchpad for disable-while-typing.
  environment.etc."libinput/local-overrides.quirks".text = ''
    [keyd virtual keyboard]
    MatchUdevType=keyboard
    MatchName=keyd virtual keyboard
    AttrKeyboardIntegration=internal
  '';

  # libinput cannot ignore a palm already resting on the pad when typing starts.
  systemd.services.palm-guard = {
    description = "Disable the built-in trackpad briefly while typing";
    wantedBy = [ "multi-user.target" ];
    after = [ "keyd.service" ];
    wants = [ "keyd.service" ];
    # keyd creates its virtual keyboard a moment after it starts; keep
    # retrying instead of hitting the start rate limit.
    unitConfig.StartLimitIntervalSec = 0;
    environment = {
      PALM_GUARD_HOLD = "0.5";
      PALM_GUARD_KEYBOARD = "keyd virtual keyboard";
    };
    serviceConfig = {
      ExecStart = "${palmGuard}/bin/palm-guard";
      ExecStopPost = "-${palmGuard}/bin/palm-guard --release";
      Restart = "on-failure";
      RestartSec = 2;
    };
  };

  services.upower.enable = true;
  services.fstrim.enable = true;
  services.ospk.enable = true;
  environment.systemPackages = [ pkgs.brightnessctl ];

  users.users.${userConfig.username} = {
    extraGroups = [ "input" "video" ];
    # Written by Aurora's first-boot setup (its generated owner.nix); the same
    # password also unlocks the disk.
    hashedPasswordFile = "/var/lib/aurora/owner-password.hash";
  };

  zramSwap = {
    enable = true;
    memoryPercent = 50;
    algorithm = "zstd";
  };

  nix.settings = {
    substituters = [ "https://hyprland.cachix.org" ];
    trusted-public-keys = [
      "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
    ];
  };

  environment.sessionVariables = {
    XDG_PICTURES_DIR = "${userConfig.homeDirectory}/Pictures";
    HYPRSHOT_DIR = "${userConfig.homeDirectory}/Pictures/screenshots";
    NIXOS_OZONE_WL = "1";
  };

  programs.fish.shellAliases.vim = "nvim";
}
