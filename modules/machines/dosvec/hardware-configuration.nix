# The hermes pool has no fileSystems entries on purpose: zfs.nix imports it
# and ZFS mounts datasets from their mountpoint properties, so declaring them
# here would double-mount.
{ config, lib, pkgs, modulesPath, ... }:

{
  imports =
    [
      (modulesPath + "/installer/scan/not-detected.nix")
    ];

  boot.initrd.availableKernelModules = [ "xhci_pci" "ahci" "nvme" "usbhid" "usb_storage" "sd_mod" ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-intel" ];
  boot.kernelParams = [
    "pcie_aspm=off"
    "zfs.zfs_arc_max=8589934592"
    "cpufreq.default_governor=performance"
    "transparent_hugepage=madvise"
  ];
  boot.extraModulePackages = [ ];

  # The hermes pool disks: ZFS schedules its own I/O.
  services.udev.extraRules = ''
    ACTION=="add|change", KERNEL=="sd[bcdefgh]", ATTR{queue/scheduler}="none"
  '';

  # k3s pods, Sonarr/Radarr watchers and Alloy log tailing exhaust the
  # default 8192 watches.
  boot.kernel.sysctl = {
    "fs.inotify.max_user_watches" = 524288;
    "fs.inotify.max_user_instances" = 1024;
  };

  fileSystems."/" =
    {
      device = "/dev/disk/by-uuid/8df19d25-2171-4256-8eef-ef3fab4f4246";
      fsType = "ext4";
      options = [ "noatime" ];
    };

  fileSystems."/boot" =
    {
      device = "/dev/disk/by-uuid/DA5E-AC27";
      fsType = "vfat";
      options = [ "fmask=0022" "dmask=0022" ];
    };

  swapDevices = [ ];

  # Static bridge: Plex hardcodes 192.168.1.104:32400 and VMs need LAN addresses.
  networking.useDHCP = false;
  networking.bridges.br0.interfaces = [ "enp5s0" ];
  networking.interfaces.br0 = {
    ipv4.addresses = [{
      address = "192.168.1.104";
      prefixLength = 24;
    }];
  };
  networking.defaultGateway = "192.168.1.1";
  networking.nameservers = [ "1.1.1.1" "1.0.0.1" ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
