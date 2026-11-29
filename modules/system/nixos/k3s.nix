{ config, pkgs, lib, ... }:

{
  services.k3s = {
    enable = true;
    role = "server";

    extraFlags = toString [
      "--disable=traefik"
      "--disable=servicelb"
      "--data-dir=/mnt/hermes/docker/k3s"
      "--write-kubeconfig-mode=0644"
      # Room for soju (6697) and enshrouded (15636/15637) NodePorts.
      "--service-node-port-range=53-32767"
    ];

    containerdConfigTemplate = ''
      {{ template "base" . }}

      [plugins."io.containerd.grpc.v1.cri".containerd.runtimes.nvidia]
      privileged_without_host_devices = false
      runtime_engine = ""
      runtime_root = ""
      runtime_type = "io.containerd.runc.v2"
    '';

  };

  systemd.services.k3s = {
    after = [ "zfs.target" "network-online.target" "nvidia-container-toolkit-cdi-generator.service" ];
    wants = [ "zfs.target" "network-online.target" "nvidia-container-toolkit-cdi-generator.service" ];
    # kine v0.16.5 crashes k3s when a compaction passes its 5s timeout, and
    # compactions take up to a minute under pool I/O. Drop once k3s ships
    # kine v0.16.6/v0.17.3 (k3s-io/kine#806).
    environment.KINE_COMPACT_TIMEOUT = "5m";
  };

  # Without a drain, hostPath and GPU pods leave stale etcd entries that cause
  # duplicate pods on next boot.
  systemd.services.k3s-node-drain = {
    description = "Drain k3s node before shutdown";
    after = [ "k3s.service" ];
    before = [ "shutdown.target" "reboot.target" "halt.target" ];
    wantedBy = [ "multi-user.target" ];
    unitConfig = {
      DefaultDependencies = false;
    };
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      Environment = "KUBECONFIG=/etc/rancher/k3s/k3s.yaml";
      ExecStart = "${pkgs.coreutils}/bin/true";
      ExecStop = pkgs.writeShellScript "k3s-drain" ''
        ${pkgs.kubectl}/bin/kubectl cordon "${config.networking.hostName}"
        ${pkgs.kubectl}/bin/kubectl drain "${config.networking.hostName}" \
          --delete-emptydir-data \
          --ignore-daemonsets \
          --force \
          --grace-period=30 \
          --timeout=60s
      '';
      TimeoutStopSec = 90;
    };
  };

  networking.firewall = {
    trustedInterfaces = [
      "cni0"
      "flannel.1"
    ];

    allowedTCPPorts = [ 6443 ];
  };

  environment.systemPackages = with pkgs; [
    kubectl
    kubernetes-helm
    kustomize # kubectl's built-in kustomize can't run exec plugins (KSOPS).
    kustomize-sops
    k9s
    stern
    kubectx
  ];

  environment.variables = {
    KUBECONFIG = "/etc/rancher/k3s/k3s.yaml";
  };

}
