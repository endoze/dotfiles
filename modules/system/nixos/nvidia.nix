{ pkgs, config, lib, ... }:

{
  boot = {
    initrd = {
      kernelModules = [ "nvidia" "nvidia_modeset" "nvidia_drm" ];
    };
    # No extraModulePackages: hardware.nvidia supplies the module, and adding
    # one here pins a mismatched second copy.
  };

  hardware = {
    graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [
        nvidia-vaapi-driver
      ];
      extraPackages32 = with pkgs.pkgsi686Linux; [ libva ];
    };

    nvidia-container-toolkit = {
      enable = true;
      mount-nvidia-executables = true;
    };

    nvidia = {
      package = config.boot.kernelPackages.nvidiaPackages.latest;

      modesetting.enable = true;
      # Suspend breaks without it (NVIDIA firmware bugs).
      powerManagement.enable = true;
      open = true;
      nvidiaPersistenced = true;
    };
  };

  environment.variables = {
    GBM_BACKEND = "nvidia-drm";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
    LIBVA_DRIVER_NAME = "nvidia";
    __GL_GSYNC_ALLOWED = "1";
    __GL_VRR_ALLOWED = "1";
    __GL_MaxFramesAllowed = "1";
    __GL_YIELD = "USLEEP";
  };
}
