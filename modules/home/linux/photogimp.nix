{ config, pkgs, lib, ... }:

let
  # After bumping, delete the sentinel below so the new files get seeded.
  photogimp = pkgs.fetchFromGitHub {
    owner = "Diolinux";
    repo = "PhotoGIMP";
    rev = "078d83ad94130d69b31be3b6ec9f26d662c23911"; # tag 3.0
    sha256 = "sha256-R9MMidsR2+QFX6tu+j5k2BejxZ+RGwzA0DR9GheO89M=";
  };

  # PhotoGIMP ships its config under the Flatpak path.
  photogimpConfig = "${photogimp}/.var/app/org.gimp.GIMP/config/GIMP/3.0";

  gimpConfigDir = "${config.home.homeDirectory}/.config/GIMP/3.0";
  localShareDir = "${config.home.homeDirectory}/.local/share";

  cp = "${pkgs.coreutils}/bin/cp";
  chmod = "${pkgs.coreutils}/bin/chmod";
  mkdir = "${pkgs.coreutils}/bin/mkdir";
in
{
  # Copied writable, not linked: GIMP rewrites these files at runtime. Seeded
  # once so changes made in GIMP survive rebuilds.
  home.activation.photogimpSeed =
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      sentinel="${gimpConfigDir}/.photogimp-applied"
      if [ ! -e "$sentinel" ]; then
        $DRY_RUN_CMD ${mkdir} -p "${gimpConfigDir}" "${localShareDir}"

        # -f replaces any read-only files already there.
        $DRY_RUN_CMD ${cp} -rf --no-preserve=mode \
          "${photogimpConfig}/." "${gimpConfigDir}/"

        $DRY_RUN_CMD ${cp} -rf --no-preserve=mode \
          "${photogimp}/.local/share/." "${localShareDir}/"

        $DRY_RUN_CMD ${chmod} -R u+w "${gimpConfigDir}"
        $DRY_RUN_CMD touch "$sentinel"
      fi
    '';
}
