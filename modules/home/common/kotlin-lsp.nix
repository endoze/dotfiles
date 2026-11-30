{ ... }:

# JetBrains' standalone Kotlin LSP is not in nixpkgs. The release ships a
# bundled JetBrains Runtime; on Linux, autoPatchelf fixes up its native
# libraries for NixOS.
let
  version = "271.3588.0";
  baseUrl = "https://download.jetbrains.com/language-server/kotlin-server/${version}";
  sources = {
    x86_64-linux = {
      url = "${baseUrl}/kotlin-server-${version}.tar.gz";
      hash = "sha256-AjLPlZ/1nhOMfOLoZlAYykYiytEIjWOqcn5bT2znNxc=";
    };
    aarch64-linux = {
      url = "${baseUrl}/kotlin-server-${version}-aarch64.tar.gz";
      hash = "sha256-oxg1dUkE+2KGqXS7QV7b3pcaGfuBZG/UMWAfV88z/1I=";
    };
    x86_64-darwin = {
      url = "${baseUrl}/kotlin-server-${version}.sit";
      hash = "sha256-dWhecnt7sK3MnRfZqVXRCOS/bmwZpuyDjZcxXaUMuFo=";
    };
    aarch64-darwin = {
      url = "${baseUrl}/kotlin-server-${version}-aarch64.sit";
      hash = "sha256-23LwK0pwk2Ez1m/751QLvtHaN0CrSCLcZoTt0E5RspY=";
    };
  };
in
{
  nixpkgs.overlays = [
    (final: prev: {
      kotlin-lsp = prev.stdenv.mkDerivation ({
        pname = "kotlin-lsp";
        inherit version;

        src = prev.fetchurl sources.${prev.stdenv.hostPlatform.system};

        nativeBuildInputs =
          prev.lib.optionals prev.stdenv.isLinux [ prev.autoPatchelfHook ]
          ++ prev.lib.optionals prev.stdenv.isDarwin [ prev.unzip ];
        buildInputs = prev.lib.optionals prev.stdenv.isLinux [
          prev.freetype
          prev.stdenv.cc.cc.lib
          prev.zlib
        ];

        # The server runs with java.awt.headless=true, so the runtime's GUI
        # and audio libraries are never loaded.
        autoPatchelfIgnoreMissingDeps = [
          "libX11.so.6"
          "libXext.so.6"
          "libXi.so.6"
          "libXrender.so.1"
          "libXtst.so.6"
          "libasound.so.2"
          "libwayland-client.so.0"
          "libwayland-cursor.so.0"
          "libxkbcommon.so.0"
        ];

        dontStrip = true;
        # Fixup would modify the runtime's code-signed macOS binaries.
        dontFixup = prev.stdenv.isDarwin;

        # A wrapper rather than a symlink: the launcher locates its install
        # directory from its own path.
        installPhase = ''
          mkdir -p $out/share/kotlin-lsp $out/bin
          cp -r . $out/share/kotlin-lsp
          cat > $out/bin/intellij-server <<EOF
          #!${prev.runtimeShell}
          exec $out/share/kotlin-lsp/bin/intellij-server "\$@"
          EOF
          chmod +x $out/bin/intellij-server
        '';

        meta = {
          description = "JetBrains' official Kotlin language server";
          homepage = "https://github.com/Kotlin/kotlin-lsp";
          mainProgram = "intellij-server";
          platforms = builtins.attrNames sources;
          sourceProvenance = with prev.lib.sourceTypes; [
            binaryBytecode
            binaryNativeCode
          ];
        };
      } // prev.lib.optionalAttrs prev.stdenv.isDarwin {
        # The macOS .sit archives are zip files.
        unpackCmd = "unzip -q $curSrc";
      });
    })
  ];
}
