# dosvec - headless home server (k3s, ZFS, NVIDIA, Coral TPU)
{ config, pkgs, lib, userConfig ? { }, systemConfig ? { }, sourceRoot, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./zfs-datasets.nix
    ../../system/meta/cli-nixos.nix
    ../../system/nixos/zfs.nix
    ../../system/nixos/k3s.nix
    ../../system/nixos/nvidia-headless.nix
    ../../system/nixos/coral-tpu.nix
    ../../system/nixos/tailscale.nix
    ../../system/nixos/r8125.nix
    ../../system/nixos/nix-ld.nix
    ../../system/nixos/attic-cache.nix
  ];

  sops = {
    age.keyFile = "/home/${userConfig.username}/.config/sops/age/keys.txt";
    defaultSopsFile = sourceRoot + "/secrets/dosvec.enc.yaml";
    secrets = {
      "tailscale-authkey" = { };
      "attic-admin-key" = {
        sopsFile = sourceRoot + "/secrets/shared.enc.yaml";
      };
    };
  };

  services.tailscale = {
    useRoutingFeatures = "server";
    authKeyFile = config.sops.secrets."tailscale-authkey".path;
    extraUpFlags = [
      "--exit-node="
      "--accept-routes=false"
      "--accept-dns=false" # Prevent DNS conflict with Pi-hole
      "--advertise-exit-node"
      "--advertise-routes=192.168.1.0/24"
      "--advertise-tags=tag:container" # Required for legacy ACLs
    ];
  };
  # The auth key is a sops secret, so it must be decrypted first.
  systemd.services.tailscaled-autoconnect = {
    after = [ "sops-nix.service" ];
    wants = [ "sops-nix.service" ];
  };

  # ZFS refuses to import the pool if this changes; it is dosvec's real hostId.
  networking.hostId = "3b586205";

  networking.hostName = "dosvec";

  services.xserver.enable = false;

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
    extraGroups = [ "wheel" "docker" "coral" ];
    # Keeps the rex user service running with no one logged in.
    linger = true;
  };

  # Temporary passwordless sudo for initial setup
  security.sudo.extraRules = [
    {
      users = [ userConfig.username ];
      commands = [
        { command = "ALL"; options = [ "NOPASSWD" ]; }
      ];
    }
  ];

  networking.firewall = {
    enable = true;

    allowedTCPPorts = [
      22 # SSH
      53 # Pi-hole DNS
      80 # HTTP
      443 # HTTPS
      6443 # k3s API
      6697 # Soju IRC
      1984 # HomeKit bridge pairing (go2rtc HAP)
      7000 # FRP
      8554 # Frigate RTSP
      8555 # Frigate WebRTC
      32400 # Plex
      58946 # Deluge torrent
    ];

    allowedUDPPorts = [
      53 # Pi-hole DNS
      5353 # mDNS (HomeKit bridge discovery)
      8443 # HomeKit bridge video (SRTP)
      8555 # Frigate WebRTC
      15636 # Enshrouded game
      15637 # Enshrouded query
      58946 # Deluge torrent
    ];
  };

  programs.fish = {
    enable = true;
    shellAliases = {
      vim = "nvim";
      k = "kubectl";
      kgp = "kubectl get pods";
      kga = "kubectl get all";
      kgn = "kubectl get nodes";
    };
  };

  environment.systemPackages = with pkgs; [
    htop
    btop
    iotop
    nethogs

    iperf3
    nmap
    tcpdump

    dive
    cri-tools
  ];

  services.udev.extraRules = ''
    ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/scheduler}="none"
  '';

  services.fstrim.enable = true;

  services.irqbalance.enable = true;

  boot.kernel.sysctl = {
    "vm.vfs_cache_pressure" = 50;
    "vm.min_free_kbytes" = 131072; # Prevents allocation stalls during GPU ops
    "vm.dirty_ratio" = 10;
    "vm.dirty_background_ratio" = 3;

    "fs.file-max" = 2097152;

    "net.core.default_qdisc" = "fq"; # BBR needs fq for pacing
    "net.ipv4.tcp_congestion_control" = "bbr";

    "net.core.rmem_max" = 16777216;
    "net.core.wmem_max" = 16777216;
    "net.ipv4.tcp_rmem" = "4096 87380 16777216";
    "net.ipv4.tcp_wmem" = "4096 65536 16777216";

    # Enshrouded (Unity) never calls setsockopt, so it gets these defaults.
    "net.core.rmem_default" = 1048576;
    "net.core.wmem_default" = 1048576;
    "net.ipv4.udp_rmem_min" = 16384;
    "net.ipv4.udp_wmem_min" = 16384;
    "net.ipv4.udp_mem" = "65536 131072 262144";

    "net.core.netdev_max_backlog" = 16384;
    "net.core.somaxconn" = 8192;
    "net.ipv4.tcp_fastopen" = 3;
    "net.ipv4.tcp_max_syn_backlog" = 8192;
    "net.ipv4.tcp_tw_reuse" = 1;

    # The defaults fill up with k3s pods and their veth/cni0/flannel interfaces.
    "net.netfilter.nf_conntrack_max" = 131072;
    "net.ipv4.neigh.default.gc_thresh1" = 4096;
    "net.ipv4.neigh.default.gc_thresh2" = 8192;
    "net.ipv4.neigh.default.gc_thresh3" = 16384;

    # Strict mode drops legitimate packets on br0/flannel/tailscale.
    "net.ipv4.conf.all.rp_filter" = 2;
    "net.ipv4.conf.default.rp_filter" = 2;
  };
}
