{
  description = "Endoze's dotfiles - Multi-platform Nix configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Does not follow nixpkgs: its signed cache covers the kernel and Mesa
    # only for its own pinned nixpkgs, so m3-nix builds on that pin.
    aurora = {
      url = "github:aurora-silicon/nixos-aurora/channel-testing";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    claude-desktop = {
      url = "github:k3d3/claude-desktop-linux-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    elephant = {
      url = "github:abenz1267/elephant";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Fixes the empty tray until eww PR #1441 lands; overlaid in lib/default.nix.
    eww = {
      url = "github:endoze/eww/fix/status-notification-watcher";
      flake = false;
    };
    herdr = {
      url = "github:ogulcancelik/herdr";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.rust-overlay.follows = "rust-overlay";
    };
    # Does not follow nixpkgs: it builds against the pre-1.0 libghostty-vt in
    # its own pin, and libghostty-vt 1.0 would likely break the build.
    ghostcon = {
      url = "github:endoze/ghostcon";
    };
    hyprland = {
      # Does not follow nixpkgs: Hyprland is built and cached against its own pin.
      url = "github:hyprwm/Hyprland";
    };
    ironbar = {
      url = "github:JakeStanger/ironbar";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    linkvm = {
      url = "git+ssh://git@github.com/endoze/linkvm?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    mac-app-util = {
      url = "github:hraban/mac-app-util";
      # Follows nixpkgs because SBCL < 2.6.6 cannot start on macOS 27
      # (fixed-address mmap at 0x300100000 is refused).
      inputs.nixpkgs.follows = "nixpkgs";
      # Only cl-nix-lite's overlay is used, which ignores its nixpkgs, and
      # treefmt-nix only backs upstream's own format checks.
      inputs.cl-nix-lite.inputs.nixpkgs.follows = "nixpkgs";
      inputs.cl-nix-lite.inputs.treefmt-nix.inputs.nixpkgs.follows = "nixpkgs";
      inputs.treefmt-nix.inputs.nixpkgs.follows = "nixpkgs";
    };
    matcha = {
      url = "github:endoze/matcha/fix/scard-cgo-enabled";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    monban = {
      url = "git+ssh://git@github.com/endoze/monban?ref=master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-cachyos-kernel = {
      # Does not follow nixpkgs: the kernel builds against its own pin.
      url = "github:xddxdd/nix-cachyos-kernel/release";
    };
    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    ospk = {
      url = "git+ssh://git@github.com/endoze/ospk?ref=master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Pinned to the v0.16.4 commit, with no nixpkgs follows, so Rune rebuilds
    # from source only when this rev changes.
    rex-rune.url = "github:shuv1337/rex-rune/023241fe5d8fd1aae658c93f7edd4f66b07f2ce4";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    shirase = {
      url = "git+ssh://git@github.com/endoze/shirase?ref=master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    walker = {
      url = "github:abenz1267/walker";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.elephant.follows = "elephant";
    };
    # Follows nixpkgs because virgl_test_server loads the host's Mesa from
    # /run/opengl-driver, which needs the same glibc. virglrenderer-nvidia and
    # the guest Vulkan stack build from source, untested upstream on this pin.
    waydroid-nvidia-nix = {
      url = "github:yigexuanmu/waydroid-nvidia-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, ... }@inputs:
    let
      lib = inputs.nixpkgs.lib;

      userInfo = {
        username = "endoze";
        fullName = "Endoze";
        userEmail = "endoze@users.noreply.github.com";
        gpgKey = "10F9D3F8CE44AC75";
      };

      dotfilesLib = import ./lib { inherit inputs self userInfo; };
      inherit (dotfilesLib) mkHome mkDarwinSystem mkNixosSystem mkUserConfig mkSystemConfig nixpkgsFor checkMachines;

      machines = checkMachines {
        macbook = { system = "aarch64-darwin"; os = "darwin"; };
        workmac = { system = "aarch64-darwin"; os = "darwin"; };
        archimedes = { system = "x86_64-linux"; os = "nixos"; };
        dosvec = { system = "x86_64-linux"; os = "nixos"; };
        # Home-manager only: Nix's Mesa has no M3 GPU support, so the kernel
        # and Mesa stay on pacman.
        m3-omarchy = { system = "aarch64-linux"; os = "home"; };
        m3-nix = {
          system = "aarch64-linux";
          os = "nixos";
          nixpkgsInput = inputs.aurora.inputs.nixpkgs;
          nixosExtraModules = [
            inputs.aurora.inputs.apple-silicon.nixosModules.default
            inputs.aurora.nixosModules.default
            inputs.aurora.nixosModules.image
            inputs.aurora.nixosModules.installed
            inputs.monban.nixosModules.default
            inputs.ospk.nixosModules.default
            ({ ... }: {
              nixpkgs.overlays = [
                inputs.aurora.inputs.apple-silicon.overlays.default
                inputs.aurora.overlays.default
              ];
            })
          ];
        };
        deadmau5 = {
          system = "x86_64-linux";
          os = "nixos";
          nixosExtraModules = [
            inputs.monban.nixosModules.default
            inputs.linkvm.nixosModules.default
            inputs.ospk.nixosModules.default
            ({ ... }: { nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.pinned ]; })
            inputs.waydroid-nvidia-nix.nixosModules.waydroid-nvidia
          ];
        };
      };

      machinesWithOs = os: lib.filterAttrs (_: m: m.os == os) machines;

      # Outside the registry: a container image, not a host, with no GPG key
      # and a minimal home-manager build.
      dockerUserConfig = (mkUserConfig { system = "x86_64-linux"; }) // { gpgKey = ""; };
      dockerHome = mkHome {
        name = "docker";
        system = "x86_64-linux";
        userConfig = dockerUserConfig;
        systemName = "docker-nix";
        minimal = true;
      };
    in
    {
      homeConfigurations = (lib.mapAttrs
        (name: m: mkHome {
          inherit name;
          inherit (m) system;
          extraModules = m.homeExtraModules;
        })
        machines) // { docker = dockerHome; };

      darwinConfigurations = lib.mapAttrs
        (name: m: mkDarwinSystem {
          inherit name;
          extraModules = m.darwinExtraModules;
        })
        (machinesWithOs "darwin");

      nixosConfigurations = lib.mapAttrs
        (name: m: mkNixosSystem {
          inherit name;
          inherit (m) system nixpkgsInput;
          extraModules = m.nixosExtraModules;
        })
        (machinesWithOs "nixos");

      packages.x86_64-linux = {
        dockerUserSetup = (import ./modules/machines/docker/system.nix {
          pkgs = nixpkgsFor.x86_64-linux;
          userConfig = dockerUserConfig;
          inherit lib;
        }).userSetupScript;

        dockerImage = (import ./modules/machines/docker/container.nix {
          pkgs = nixpkgsFor.x86_64-linux;
          userConfig = dockerUserConfig;
          systemConfig = mkSystemConfig "docker-nix";
          sourceRoot = self;
          inherit inputs lib;
        }).dockerImage;

        mise-compile = (import ./modules/system/nixos/mise-fhs-env.nix {
          pkgs = nixpkgsFor.x86_64-linux;
        }).package;
      };

      devShells.x86_64-linux.mise-compile = (import ./modules/system/nixos/mise-fhs-env.nix {
        pkgs = nixpkgsFor.x86_64-linux;
      }).shell;
    };
}
