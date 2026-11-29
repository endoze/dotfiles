{ config, pkgs, lib, userConfig, ... }:

{

  home.packages = with pkgs; [
    neovim

    sqls
    dockerfile-language-server
    elixir-ls
    gopls
    helm-ls
    hyprls
    lua-language-server
    marksman
    nil
    bash-language-server
    typescript-language-server
    typescript
    roslyn-ls
    pyright
    taplo
    templ
    terraform-ls
    vscode-langservers-extracted
    wgsl-analyzer
    yaml-language-server

    black
    ktlint
    nixpkgs-fmt
    prettierd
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
  ];

  xdg.configFile = {
    "nvim".source = config.lib.file.mkOutOfStoreSymlink "${userConfig.dotfilesPath}/config/nvim";
  };
}
