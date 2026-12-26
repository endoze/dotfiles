{ inputs, self, userInfo }:

let
  lib = inputs.nixpkgs.lib;

  supportedSystems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ];
  forAllSystems = lib.genAttrs supportedSystems;

  nixpkgsFor = forAllSystems (system: import inputs.nixpkgs {
    inherit system;
    config.allowUnfree = true;
    overlays = [
      inputs.nur.overlays.default
      # eww PR #1441 changes no Cargo files, so swapping src alone keeps
      # nixpkgs' cargoHash valid. Re-check if the branch touches Cargo.lock.
      (final: prev: {
        eww = prev.eww.overrideAttrs (_: {
          src = inputs.eww;
          version = "0.6.0-unstable-pr1441";
        });
      })
      # gnustep-base (needed by unar) fails to configure under Clang 23.
      # Drop once the nixpkgs-unstable pin carries these upstream patches.
      (final: prev: {
        gnustep-base = prev.gnustep-base.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [
            (final.fetchpatch {
              url = "https://github.com/gnustep/libs-base/commit/bace6f54fd5fb882cb3adc79c87cc82d5c6d9c70.patch";
              hash = "sha256-+dYOpMulyB2A4O2yILrE0EhrerEmhmN1jY4xwgdxcYo=";
            })
            (final.fetchpatch {
              url = "https://github.com/gnustep/libs-base/commit/4a61eee44f537e5f83f68d447c29a6e5b6e40fdc.patch";
              hash = "sha256-f3v4JxHnUnIoyfecXx4B051OKyWXLLpHrUZbP9N4WYI=";
            })
          ];
        });
      })
    ];
  });

  isDarwin = system: builtins.elem system [ "aarch64-darwin" "x86_64-darwin" ];

  mkSystemConfig = name: { hostName = name; computerName = name; };

  mkUserConfig = { system }:
    let homeBase = if isDarwin system then "/Users" else "/home";
    in userInfo // {
      homeDirectory = "${homeBase}/${userInfo.username}";
      dotfilesPath = "${homeBase}/${userInfo.username}/.dotfiles";
    };

  mkSpecialArgs = { userConfig, systemName }: {
    inherit inputs userConfig;
    systemConfig = mkSystemConfig systemName;
    sourceRoot = self;
  };

  mkHome = { name, system, userConfig ? mkUserConfig { inherit system; }, systemName ? name, extraModules ? [ ], minimal ? false }:
    let
      osModules =
        if minimal then [ ]
        else if isDarwin system then [
          inputs.mac-app-util.homeManagerModules.default
          ../modules/home/darwin.nix
        ] else [
          ../modules/home/linux.nix
        ];
      sharedModules =
        if minimal then [ ]
        else [
          inputs.sops-nix.homeManagerModules.sops
          inputs.shirase.homeManagerModules.default
        ];
    in
    inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgsFor.${system};
      modules = osModules ++ sharedModules ++ [
        ../modules/home/default.nix
        ../modules/machines/${name}/home.nix
      ] ++ extraModules;
      extraSpecialArgs = mkSpecialArgs { inherit userConfig systemName; };
    };

  mkDarwinSystem = { name, extraModules ? [ ] }:
    inputs.nix-darwin.lib.darwinSystem {
      system = "aarch64-darwin";
      modules = [
        inputs.sops-nix.darwinModules.sops
        ../modules/system/darwin/default.nix
        ../modules/machines/${name}/system.nix
      ] ++ extraModules;
      specialArgs = mkSpecialArgs {
        userConfig = mkUserConfig { system = "aarch64-darwin"; };
        systemName = name;
      };
    };

  mkNixosSystem = { name, system ? "x86_64-linux", nixpkgsInput ? null, extraModules ? [ ] }:
    let nixpkgsSrc = if nixpkgsInput == null then inputs.nixpkgs else nixpkgsInput; in
    nixpkgsSrc.lib.nixosSystem {
      inherit system;
      modules = [
        inputs.sops-nix.nixosModules.sops
        ../modules/system/nixos/default.nix
        ../modules/machines/${name}/system.nix
      ] ++ extraModules;
      specialArgs = mkSpecialArgs {
        userConfig = mkUserConfig { inherit system; };
        systemName = name;
      };
    };

  machineModule = {
    options = {
      system = lib.mkOption {
        type = lib.types.enum supportedSystems;
        description = "Nix system tuple for this machine.";
      };
      os = lib.mkOption {
        # "home": home-manager only, for a non-NixOS Linux host (e.g. Arch).
        type = lib.types.enum [ "darwin" "nixos" "home" ];
        description = "OS-level configuration built alongside home-manager.";
      };
      homeExtraModules = lib.mkOption {
        type = lib.types.listOf lib.types.unspecified;
        default = [ ];
      };
      darwinExtraModules = lib.mkOption {
        type = lib.types.listOf lib.types.unspecified;
        default = [ ];
      };
      nixosExtraModules = lib.mkOption {
        type = lib.types.listOf lib.types.unspecified;
        default = [ ];
      };
      nixpkgsInput = lib.mkOption {
        type = lib.types.nullOr lib.types.unspecified;
        default = null;
        description = "nixpkgs flake the NixOS system builds on; null means this flake's nixpkgs.";
      };
    };
  };

  checkMachines = raw:
    let
      evaluated = (lib.evalModules {
        modules = [
          {
            options.machines = lib.mkOption {
              type = lib.types.attrsOf (lib.types.submodule machineModule);
            };
          }
          { machines = raw; }
        ];
      }).config.machines;
      validate = name: m:
        let sysIsDarwin = isDarwin m.system; in
        if m.os == "darwin" && !sysIsDarwin then
          throw "machine '${name}': os='darwin' requires a Darwin system, got '${m.system}'"
        else if m.os == "nixos" && sysIsDarwin then
          throw "machine '${name}': os='nixos' requires a Linux system, got '${m.system}'"
        else if m.os == "home" && sysIsDarwin then
          throw "machine '${name}': os='home' requires a Linux system, got '${m.system}'"
        else m;
    in
    lib.mapAttrs validate evaluated;
in
{
  inherit nixpkgsFor isDarwin mkSystemConfig mkUserConfig mkHome mkDarwinSystem mkNixosSystem checkMachines;
}
