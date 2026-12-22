{ config, pkgs, lib, userConfig, ... }:

{
  imports = [ ./kotlin-lsp.nix ];

  home.packages = with pkgs; [
    neovim

    sqls
    docker-language-server
    elixir-ls
    gopls
    helm-ls
    hyprls
    lua-language-server
    marksman
    nil
    bash-language-server
    typescript
    phpantom-lsp
    roslyn-ls
    ruff
    templ
    terraform-ls
    tombi
    ty
    vscode-langservers-extracted
    wgsl-analyzer
    yaml-language-server

    vscode-extensions.vadimcn.vscode-lldb.adapter

    ktlint
    mago
    nixpkgs-fmt
    oxfmt
    oxlint
    shfmt
    stylua

    # snacks.nvim image rendering
    ghostscript
    tectonic
    mermaid-cli

    fd
    fzf
    mkcert
    ripgrep
    tree-sitter

    kotlin-lsp
  ];

  xdg.configFile = {
    "nvim".source = config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/nvim";
  };
}
