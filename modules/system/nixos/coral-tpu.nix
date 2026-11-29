{ config, pkgs, lib, userConfig, ... }:

{
  services.udev.extraRules = ''
    # Runtime mode
    SUBSYSTEM=="usb", ATTRS{idVendor}=="1a6e", ATTRS{idProduct}=="089a", MODE="0664", GROUP="coral"

    # DFU/bootloader mode
    SUBSYSTEM=="usb", ATTRS{idVendor}=="18d1", ATTRS{idProduct}=="9302", MODE="0664", GROUP="coral"

    SUBSYSTEM=="usb", ATTRS{idVendor}=="1a6e", MODE="0664", GROUP="coral"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="18d1", MODE="0664", GROUP="coral"
  '';

  users.groups.coral = { };

  users.users.${userConfig.username}.extraGroups = [ "coral" ];

  environment.systemPackages = with pkgs; [
    usbutils
  ];
}
