# Keeps Realtek RTL8156B 2.5GbE adapters at full download speed. macOS 15 and
# later pick a USB block size that caps downloads near 1.95 Gbit/s and set it
# again on every plug-in, so an agent puts the smaller size back. It is idle
# on a Mac with no such adapter attached.
{ config, pkgs, lib, ... }:

let
  blockSize = 24572;

  ncmsize = pkgs.stdenv.mkDerivation {
    pname = "ncmsize";
    version = "1.0.2";

    src = pkgs.fetchFromGitHub {
      owner = "endoze";
      repo = "rtl8156b-macos";
      rev = "65f57e4e3402c0c4372966e5920f84111731742e";
      hash = "sha256-tDEtd+PstMgYYGHOEpnn0e4z1iXS4HlmSd30+ndBIk8=";
    };

    buildPhase = ''
      runHook preBuild
      $CC -O2 -o ncmsize ncmsize.c -framework IOKit -framework CoreFoundation
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 ncmsize $out/bin/ncmsize
      runHook postInstall
    '';

    meta = {
      description = "Sets the NCM block size of Realtek USB Ethernet adapters";
      homepage = "https://github.com/endoze/rtl8156b-macos";
      license = lib.licenses.mit;
      mainProgram = "ncmsize";
      platforms = lib.platforms.darwin;
    };
  };

  logFile = "${config.home.homeDirectory}/Library/Logs/ncmsize.log";
in
{
  home.packages = [ ncmsize ];

  launchd.agents.ncmsize = {
    enable = true;
    config = {
      ProgramArguments = [
        (lib.getExe ncmsize)
        "-d"
        "run"
        "-b"
        (toString blockSize)
      ];
      RunAtLoad = true;
      KeepAlive.Crashed = true;
      StandardOutPath = logFile;
      StandardErrorPath = logFile;
    };
  };
}
