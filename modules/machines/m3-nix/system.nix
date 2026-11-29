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

  # Aurora's U-Boot finds its own ESP only on an NVMe controller compatible
  # with "apple,nvme-ans2"; the J516C device tree lists only the t6031/t8103
  # names, so it falls back to the first ESP on the disk (Omarchy's). Add the
  # generic name to the J516C tree in Stage 2 after Aurora rewrites it.
  patchStage2Nvme = pkgs.writeShellApplication {
    name = "m3-nix-patch-stage2-nvme";
    runtimeInputs = with pkgs; [ dtc gnugrep coreutils ];
    text = ''
      bin=''${1:-/boot/efi}/m1n1/boot.bin
      node=/soc/nvme@34dcc0000
      work=$(mktemp -d)
      trap 'rm -rf "$work"' EXIT

      [[ -f $bin ]] || { echo "m3-nix: no $bin, skipping NVMe patch"; exit 0; }

      while read -r off; do
        size=$((16#$(od -An -tx1 -j $((off + 4)) -N4 "$bin" | tr -d ' \n')))
        dd if="$bin" of="$work/dt.dtb" bs=1 skip="$off" count="$size" status=none 2>/dev/null || continue
        board=$(fdtget "$work/dt.dtb" / compatible 2>/dev/null) || continue
        grep -qw 'apple,j516c' <<<"$board" || continue

        compat=$(fdtget "$work/dt.dtb" "$node" compatible)

        if grep -qw 'apple,nvme-ans2' <<<"$compat"; then
          echo "m3-nix: Stage 2 NVMe compatible already patched"
          exit 0
        fi

        # shellcheck disable=SC2086
        fdtput -t s "$work/dt.dtb" "$node" compatible $compat apple,nvme-ans2
        need=$(stat -c %s "$work/dt.dtb")
        want=$(( ( (need - size + 63) / 64 ) * 64 + size ))
        dtc -q -I dtb -O dtb -S "$want" -o "$work/new.dtb" "$work/dt.dtb"

        {
          head -c "$off" "$bin"
          cat "$work/new.dtb"
          tail -c +$((off + size + 1)) "$bin"
        } > "$work/boot.bin"

        cp "$work/boot.bin" "$bin.tmp"
        sync "$bin.tmp"
        mv "$bin.tmp" "$bin"
        echo "m3-nix: patched Stage 2 NVMe compatible"
        exit 0
      done < <(LC_ALL=C grep -obUaF $'\xd0\x0d\xfe\xed' "$bin" | cut -d: -f1)

      echo "m3-nix: no J516C device tree in $bin, skipping NVMe patch"
    '';
  };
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

  # Aurora boots through GRUB on its own ESP; the shared systemd-boot default
  # does not apply here.
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
  boot.loader.grub.extraInstallCommands = lib.mkAfter ''
    ${patchStage2Nvme}/bin/m3-nix-patch-stage2-nvme ${config.boot.loader.efi.efiSysMountPoint}
  '';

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

  # The shared greeter forces Vulkan (deadmau5's NVIDIA). The M3's G15 GPU has
  # an OpenGL driver (aurora_dri) but no working Vulkan one, so cage exited
  # at once and left the screen black.
  programs.monban.greeterEnvironment = lib.mkForce { WLR_RENDERER = "pixman"; };

  sops = {
    # /home is its own subvolume here and is not mounted yet when secrets
    # are set up in the initrd, so the key lives on the root filesystem.
    age.keyFile = "/var/lib/sops-nix/key.txt";
    defaultSopsFile = sourceRoot + "/secrets/shared.enc.yaml";
    secrets."attic-admin-key" = { };
  };

  networking.hostName = "m3-nix";
  systemd.services.NetworkManager-wait-online.enable = false;

  services.dnsmasq-resolver.enable = true;
  services.dnsmasq.settings = {
    no-resolv = true;
    server = [ "1.1.1.1" "1.0.0.1" ];
  };
  services.resolved.settings.Resolve.Domains = lib.mkForce "~.";

  # Caps Lock: Control when held, Escape when tapped.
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

  # Switch the touchpad off briefly while typing (libinput cannot ignore a
  # palm that was already resting on the pad).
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
