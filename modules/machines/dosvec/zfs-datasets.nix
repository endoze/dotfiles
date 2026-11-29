# Expected properties of the hermes pool's datasets, plus scripts to verify
# them and to move mount points off the old Ubuntu layout.
{ config, pkgs, lib, ... }:

let
  datasets = {
    "hermes" = {
      mountpoint = "/mnt/hermes";
      compression = "lz4";
      atime = "off";
      recordsize = "128K";
    };
    "hermes/Media" = {
      mountpoint = "/mnt/hermes/Media";
      compression = "lz4";
      atime = "off";
      recordsize = "1M";
      secondarycache = "none"; # L2ARC does not help streaming reads
    };
    "hermes/backups" = {
      mountpoint = "/mnt/hermes/backups";
      compression = "lz4";
      atime = "off";
      recordsize = "128K";
    };
    "hermes/docker" = {
      mountpoint = "/mnt/hermes/docker";
      compression = "zstd";
      atime = "off";
      recordsize = "16K";
    };
    "hermes/vm_isos" = {
      mountpoint = "/mnt/hermes/vm_isos";
      compression = "lz4";
      atime = "off";
      recordsize = "1M";
    };
    "hermes/vm_storage" = {
      mountpoint = "/mnt/hermes/vm_storage";
      compression = "lz4";
      atime = "off";
      recordsize = "64K";
    };
  };

  verifyScript = pkgs.writeShellScriptBin "verify-zfs-datasets" ''
    #!/usr/bin/env bash
    set -euo pipefail

    echo "Verifying ZFS dataset properties..."
    ERRORS=0

    check_prop() {
      local dataset="$1"
      local prop="$2"
      local expected="$3"
      local actual=$(zfs get -H -o value "$prop" "$dataset" 2>/dev/null || echo "ERROR")

      if [[ "$actual" != "$expected" ]]; then
        echo "MISMATCH: $dataset $prop: expected '$expected', got '$actual'"
        ((ERRORS++)) || true
      else
        echo "OK: $dataset $prop = $expected"
      fi
    }

    check_prop "hermes" "compression" "lz4"
    check_prop "hermes" "atime" "off"

    check_prop "hermes/Media" "compression" "lz4"
    check_prop "hermes/Media" "atime" "off"
    check_prop "hermes/Media" "recordsize" "1M"
    check_prop "hermes/Media" "secondarycache" "none"

    check_prop "hermes/backups" "compression" "lz4"
    check_prop "hermes/backups" "atime" "off"

    check_prop "hermes/docker" "compression" "zstd"
    check_prop "hermes/docker" "atime" "off"
    check_prop "hermes/docker" "recordsize" "16K"

    check_prop "hermes/vm_isos" "compression" "lz4"
    check_prop "hermes/vm_isos" "atime" "off"
    check_prop "hermes/vm_isos" "recordsize" "1M"

    check_prop "hermes/vm_storage" "compression" "lz4"
    check_prop "hermes/vm_storage" "atime" "off"
    check_prop "hermes/vm_storage" "recordsize" "64K"

    echo ""
    if [[ $ERRORS -gt 0 ]]; then
      echo "Found $ERRORS mismatches!"
      exit 1
    else
      echo "All dataset properties verified successfully!"
    fi
  '';

  migrateMountpointsScript = pkgs.writeShellScriptBin "migrate-zfs-mountpoints" ''
    #!/usr/bin/env bash
    set -euo pipefail

    echo "This script will migrate ZFS mount points from /home/Endoze/Hermes/ to /mnt/hermes"
    echo "WARNING: This should only be run ONCE during initial NixOS migration!"
    echo ""
    read -p "Are you sure you want to continue? (yes/no): " confirm

    if [[ "$confirm" != "yes" ]]; then
      echo "Aborted."
      exit 1
    fi

    echo "Setting mount points..."

    zfs set mountpoint=/mnt/hermes hermes
    zfs set mountpoint=/mnt/hermes/Media hermes/Media
    zfs set mountpoint=/mnt/hermes/backups hermes/backups
    zfs set mountpoint=/mnt/hermes/docker hermes/docker
    zfs set mountpoint=/mnt/hermes/vm_isos hermes/vm_isos
    zfs set mountpoint=/mnt/hermes/vm_storage hermes/vm_storage

    echo ""
    echo "Mount points migrated successfully!"
    zfs list -o name,mountpoint
  '';

in
{
  environment.systemPackages = [
    verifyScript
    migrateMountpointsScript
  ];

  systemd.tmpfiles.rules = [
    "d /mnt/hermes 0755 root root -"
  ];
}
