{ config, pkgs, lib, ... }:

{
  nixpkgs.config.allowUnfree = true;

  imports = [
    ../common/bat.nix
    ../common/claude.nix
    ../common/databases.nix
    ../common/fastfetch.nix
    ../common/fish.nix
    ../common/git.nix
    ../common/herdr.nix
    ../common/hn-tui.nix
    ../common/jujutsu.nix
    ../common/lsd.nix
    ../common/lua.nix
    ../common/matcha.nix
    ../common/mise.nix
    ../common/neovim.nix
    ../common/pi.nix
    ../common/ruby.nix
    ../common/selene.nix
    ../common/shell-ai.nix
    ../common/sqruff.nix
    ../common/ssh.nix
    ../common/starship.nix
    ../common/tmux.nix
    ../common/weechat.nix
    ../common/zellij.nix
  ];

  home.packages = with pkgs; [
    age
    btop
    clickhouse
    cliamp
    docker
    docker-buildx
    docker-compose
    doctl
    ffmpeg
    frp
    gh-dash
    gh-stack
    htop
    imagemagick
    jq
    sqlite
    k9s
    kubectl
    kubectx
    lazydocker
    ngrok
    nix-diff
    openssl
    sops
    terraform
    tldr
    unar
    unrar
    unzip
    websocat
    worktrunk
    yq
    yt-dlp
    zip
    zsh
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
    swiftformat
    swiftlint
    trash-cli
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    clang-tools
    cmake
    dnsutils
    beamPackages.elixir
    elixir-ls
    fastfetch
    gcc
    gnumake
    inotify-tools
    less
    lsof
    lua
    luarocks
    ncdu
    nettools
    nodejs
    procps
    psmisc
    strace
    sysstat
    tcpdump
    traceroute
    usbutils
  ];
}
