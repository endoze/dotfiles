{ config, pkgs, lib, userConfig ? { }, systemConfig ? { }, sourceRoot, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../system/meta/cli-nixos.nix
    ../../system/meta/gui-nixos.nix
    ../../system/nixos/nvidia.nix
    ../../system/nixos/pipewire.nix
    ../../system/nixos/attic-cache.nix
    ../../system/nixos/plymouth.nix
    ../../system/nixos/waydroid-nvidia.nix
    ../../system/nixos/openrgb.nix
    ../../system/nixos/console.nix
  ];

  sops = {
    age.keyFile = "/home/${userConfig.username}/.config/sops/age/keys.txt";
    defaultSopsFile = sourceRoot + "/secrets/shared.enc.yaml";
    secrets."attic-admin-key" = { };
  };

  services.xserver.videoDrivers = [ "nvidia" ];

  services.dnsmasq-resolver.enable = true;

  # Explicit upstreams instead of the DHCP-provided ones. no-resolv overrides
  # the resolv-file= the nixpkgs module always emits.
  services.dnsmasq.settings = {
    no-resolv = true;
    server = [ "1.1.1.1" "1.0.0.1" ];
  };

  # Route every name to dnsmasq so the DHCP servers' default route can't win;
  # tailscale0's "~ts.net" route-domain still outranks it. NM's
  # ignore-auto-dns can't do this: NM discards it as a [connection] default
  # (NetworkManager.conf(5)).
  services.resolved.settings.Resolve.Domains = lib.mkForce "~.";

  # A buggy client flooded sshd past the default MaxStartups and left
  # sessions ESTABLISHED for hours. ClientAlive* reaps a silent peer after 90s.
  services.openssh.settings = {
    ClientAliveInterval = 30;
    ClientAliveCountMax = 3;
    MaxStartups = "30:50:200";
  };

  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true;
    openFirewall = true;
  };

  services.linkvm-client.enable = true;
  services.ospk.enable = true;

  programs.localsend = {
    enable = true;
    openFirewall = true;
  };

  # chiaki-ng console discovery: the console answers the broadcast probe with
  # a unicast reply that conntrack sees as NEW, so the firewall drops it
  # unless these discovery ports are open.
  networking.firewall.allowedUDPPortRanges = [
    { from = 9303; to = 9319; }
  ];

  # uinput is for Sunshine's virtual input devices. The nvidia-dgpu symlink
  # feeds Hyprland's AQ_DRM_DEVICES because cardN numbers swap between boots.
  services.udev.extraRules = ''
    KERNEL=="uinput", GROUP="input", MODE="0660"
    ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/scheduler}="none"
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", DRIVERS=="nvidia", SYMLINK+="dri/nvidia-dgpu"
  '';

  # Started before the bar, Sunshine races for the SNI watcher name and breaks the
  # tray. wants, not requires, so a bar flap doesn't stop sunshine.
  systemd.user.services.sunshine = {
    after = [ "graphical-session.target" "eww.service" "ironbar.service" ];
    wants = [ "graphical-session.target" "eww.service" "ironbar.service" ];
    serviceConfig.Restart = "on-failure";
  };

  # The agent registers its tray icon once at startup and never retries, so it
  # must start after the bar owns the SNI watcher name.
  systemd.user.services.linkvm-agent = {
    after = [ "eww.service" "ironbar.service" ];
    wants = [ "eww.service" "ironbar.service" ];
  };

  # extraSetFlags, not extraUpFlags: extraUpFlags needs authKeyFile, which this host lacks.
  services.tailscale = {
    useRoutingFeatures = "server";
    extraSetFlags = [
      "--exit-node="
      "--accept-routes=false"
      "--advertise-exit-node"
      "--advertise-routes=10.0.0.0/24" # this host's LAN; 192.168.1.0/24 is dosvec's
      "--operator=${userConfig.username}" # lets the tray icon change prefs without root
    ];
  };

  networking.hostName = systemConfig.hostName or "deadmau5";

  # Wifi-only host: wait-online blocks graphical.target for up to 60s on slow association
  systemd.services.NetworkManager-wait-online.enable = false;

  # Without wait-online, attic starts pre-association and fails on DNS until wifi is up
  systemd.services.attic-watch-store = {
    unitConfig.StartLimitIntervalSec = 0;
    serviceConfig.RestartSec = lib.mkForce "30s";
  };

  time.timeZone = "America/New_York";

  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  users.users."${userConfig.username}" = {
    extraGroups = [ "pipewire" "input" "kvm" ];
  };

  boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest;

  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  boot.kernelParams = [
    "mitigations=off" # deliberate: trades Spectre/Meltdown protection for ~5-15% CPU perf
    "split_lock_detect=off" # split-lock penalty stalls some Proton games
    "transparent_hugepage=madvise"
    "threadirqs"
    "nowatchdog"
    "nmi_watchdog=0"
    "quiet"
    "loglevel=3"
    "nvidia_drm.fbdev=1"
  ];

  boot.extraModprobeConfig = ''
    options nvidia NVreg_UsePageAttributeTable=1
    options nvidia NVreg_PreserveVideoMemoryAllocations=1
    options nvidia NVreg_TemporaryFilePath=/var/tmp
  '';

  boot.kernel.sysctl = {
    "vm.swappiness" = 150; # high because swap is zram
    "vm.vfs_cache_pressure" = 50;
    "vm.dirty_bytes" = 268435456;
    "vm.dirty_background_bytes" = 134217728;
    "vm.dirty_writeback_centisecs" = 1000;
    "vm.dirty_expire_centisecs" = 1000;
    "vm.compaction_proactiveness" = 0;
    "vm.watermark_boost_factor" = 1;
    "vm.min_free_kbytes" = 131072; # avoids allocation stalls during CUDA work
    "vm.overcommit_memory" = 1; # Ollama and Proton overcommit
    "vm.page_lock_unfairness" = 1;
    "vm.page-cluster" = 0; # zram swap gains nothing from readahead

    "kernel.split_lock_mitigate" = 0;
    "kernel.printk" = "3 3 3 3";

    "net.core.netdev_max_backlog" = 16384;
    "net.core.somaxconn" = 8192;
    "net.ipv4.tcp_fastopen" = 3;
    "net.ipv4.tcp_max_syn_backlog" = 8192;
    "net.ipv4.tcp_tw_reuse" = 1;
  };

  powerManagement.cpuFreqGovernor = "performance";

  services.scx = {
    enable = true;
    scheduler = "scx_lavd";
    extraArgs = [ "--performance" ];
  };

  zramSwap = {
    enable = true;
    memoryPercent = 50;
    algorithm = "zstd";
    priority = 100;
  };

  fileSystems."/home/${userConfig.username}/Windows" = {
    device = "/dev/disk/by-uuid/8226F72326F716BF";
    fsType = "ntfs3";
    options = [
      "uid=1000"
      "gid=100"
      "umask=022"
      "nofail"
      "x-systemd.automount"
    ];
  };

  fileSystems."/home/${userConfig.username}/Storage2" = {
    device = "/dev/disk/by-uuid/b58c9f46-64a8-435c-8252-bf038b82dcc6";
    fsType = "ext4";
    options = [
      "nofail"
      "x-systemd.automount"
      "noatime"
    ];
  };

  # A bind mount, not a symlink, so realpath stays ~/Projects and direnv allow
  # hashes, nix gcroots and jj workspace paths keep working.
  fileSystems."/home/${userConfig.username}/Projects" = {
    device = "/home/${userConfig.username}/Storage2/Projects";
    fsType = "none";
    options = [
      "bind"
      "nofail"
      "x-systemd.automount"
      "x-systemd.requires-mounts-for=/home/${userConfig.username}/Storage2"
    ];
  };

  services.fstrim.enable = true;

  services.irqbalance.enable = true;

  nix.settings = {
    substituters = [
      "https://hyprland.cachix.org"
      "https://cache.nixos-cuda.org"
    ];
    # The lantian CachyOS kernel cache is out after a compromise, so the
    # kernel builds locally. Re-add it once it has a new signing key:
    # https://github.com/xddxdd/nix-cachyos-kernel/issues/110
    trusted-public-keys = [
      "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    ];
    download-buffer-size = 524288000;
  };

  environment.sessionVariables = {
    XDG_PICTURES_DIR = "${userConfig.homeDirectory}/Pictures";
    HYPRSHOT_DIR = "${userConfig.homeDirectory}/Pictures/screenshots";
    NIXOS_OZONE_WL = "1";

    PROTON_USE_NTSYNC = "1";
    PROTON_ENABLE_WAYLAND = "1"; # per-game opt-out: PROTON_ENABLE_WAYLAND=0 %command%

    __GL_SHADER_DISK_CACHE = "1";
    __GL_SHADER_DISK_CACHE_SIZE = "10737418240";
  };

  environment.etc."claude-code/CLAUDE.md".text = ''
    # This machine: deadmau5 (NixOS, Hyprland)

    - For root, use `pkexec <cmd>`, never `sudo`. sudo fails without a
      terminal; pkexec shows me a password dialog, once per call.
    - pkexec gives the command a minimal PATH. For anything that runs other
      Nix tools, pass mine through: `pkexec env PATH="$PATH" <cmd>`.
    - System rebuild: `pkexec env PATH="$PATH" nixos-rebuild switch --flake
      ~/.dotfiles#deadmau5`. Home-manager needs no root: `home-manager
      switch --flake ~/.dotfiles#deadmau5`.
  '';

  programs.fish = {
    enable = true;
    shellAliases = {
      vim = "nvim";
    };
  };

}
