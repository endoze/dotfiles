{ config, pkgs, lib, ... }:

{
  boot.initrd.kernelModules = [ "nvidia" ];

  hardware.nvidia = {
    open = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
    nvidiaSettings = false;
    modesetting.enable = true;
    powerManagement.enable = false;
    nvidiaPersistenced = true;
  };

  boot.extraModprobeConfig = ''
    options nvidia NVreg_UsePageAttributeTable=1
  '';

  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.graphics = {
    enable = true;
    enable32Bit = false;
    extraPackages = with pkgs; [ libva-vdpau-driver libvdpau-va-gl ];
  };

  hardware.nvidia-container-toolkit = {
    enable = true;
    mount-nvidia-executables = true;
  };

  environment.systemPackages = with pkgs; [
    nvidia-container-toolkit
  ];
}
