{ config, pkgs, lib, ... }:

{
  boot = {
    supportedFilesystems = [ "zfs" ];

    zfs.forceImportRoot = false;

    zfs.forceImportAll = false;

    # Root is not on ZFS, so nothing else imports this pool at boot.
    zfs.extraPools = [ "hermes" ];

    # Loki's compactor uses copy_file_range; under snapshot/write load the
    # block-clone path blocks in txg_wait_synced() past the 122s hung-task
    # watchdog and fails the pod's liveness probe. Nothing here needs cloning.
    extraModprobeConfig = ''
      options zfs zfs_bclone_enabled=0
    '';
  };

  services.zfs = {
    autoScrub = {
      enable = true;
      interval = "monthly";
    };

    autoSnapshot = {
      enable = true;
      frequent = 4;
      hourly = 24;
      daily = 7;
      weekly = 4;
      monthly = 12;
    };

    trim = {
      enable = true;
      interval = "weekly";
    };
  };

  environment.systemPackages = with pkgs; [
    zfs
    smartmontools
    lsscsi
  ];

  systemd.services.zfs-import-cache = {
    after = [ "local-fs-pre.target" ];
    before = [ "local-fs.target" ];
  };
}
