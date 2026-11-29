# Out-of-tree driver for dosvec's 2.5GbE NIC; NixOS has no DKMS.
{ config, lib, pkgs, ... }:

let
  r8125 = config.boot.kernelPackages.callPackage
    ({ stdenv, lib, fetchFromGitHub, kernel, kernelModuleMakeFlags }:
      stdenv.mkDerivation {
        pname = "r8125";
        version = "9.016.01";

        src = fetchFromGitHub {
          owner = "awesometic";
          repo = "realtek-r8125-dkms";
          rev = "60c86586fbe22cea7ed660a629e2d1374cc26196";
          hash = "sha256-bVVIUIuQZBtJD55n60TgWR25L06v6z5WmAcZAQalzHg=";
        };

        nativeBuildInputs = kernel.moduleBuildDependencies;

        # Module aggregation expects the signed module and r8125.ko.cer that
        # kbuild's modules_install writes with nixpkgs' signing flags.
        makeFlags = kernelModuleMakeFlags ++ [
          "-C"
          "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
          "M=$(PWD)/src"
          "INSTALL_MOD_PATH=${placeholder "out"}"
          "INSTALL_MOD_DIR=updates"
          "DEPMOD=true"
        ];

        buildFlags = [ "modules" ];
        installTargets = [ "modules_install" ];

        meta = with lib; {
          description = "Realtek R8125 2.5GbE ethernet driver";
          homepage = "https://github.com/awesometic/realtek-r8125-dkms";
          license = licenses.gpl2Only;
          platforms = platforms.linux;
        };
      }
    )
    { };
in
{
  boot.extraModulePackages = [ r8125 ];
  boot.kernelModules = [ "r8125" ];
  boot.blacklistedKernelModules = [ "r8169" ]; # It claims the NIC first otherwise.
}
