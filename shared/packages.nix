{ pkgs }:

with pkgs;
[
  # General packages for development and system management
  bash-completion
  # bat, btop: installed via home-manager (programs.bat / programs.btop)
  coreutils
  # GNU sed on every target, so plain shells match Nix devshells (whose stdenv adds it)
  gnused

  # Media-related packages
  dejavu_fonts
  fd
  font-awesome
  hack-font
  noto-fonts
  noto-fonts-color-emoji
  meslo-lgs-nf

  # Node.js development tools
  nodejs_24

  # Text and terminal utilities
  fastfetch
  jetbrains-mono
  jq
  # ripgrep: installed via home-manager (programs.ripgrep)
  bat-extras.batman
  cheat
  tree
  tmux
  unzip
  zsh-powerlevel10k
  # lsd: installed via home-manager (programs.lsd)
  lazydocker
  gdu
  difftastic
  jless
  sd
  gnupg
  pandoc
  less
  moor

  # Development tools
  claude-code
  pi-coding-agent
  curl
  gh
  # delta, lazygit: installed via home-manager (programs.delta / programs.lazygit)
  nh
  nixfmt
  python3
  uv

  # telegram client
  nchat
  pvetui
  wtfutil
  navi
  act3

  # `git backup-init`: `home` remote on the homelab box (see scripts/git-backup-init.sh)
  (writeShellScriptBin "git-backup-init" (builtins.readFile ../scripts/git-backup-init.sh))
  # `git backup-clone`: fzf-pick a repo from that backup and shallow-clone it
  (writeShellScriptBin "git-backup-clone" (builtins.readFile ../scripts/git-backup-clone.sh))
  # `clog [-p] [-d]`: read a past Claude Code session in $PAGER
  (writeShellApplication {
    name = "clog";
    runtimeInputs = [
      findutils # GNU find for -printf; the find on PATH may be bfs
      fzf
      jq
    ];
    text = builtins.readFile ../scripts/clog.sh;
  })
  # `nadd <name|github-url>`: add a nixpkgs package or Homebrew cask to this config
  (writeShellApplication {
    name = "nadd";
    runtimeInputs = [
      curl
      fzf
      jq
      python3
    ];
    text = builtins.readFile ../scripts/nadd.sh;
  })
  # `update-pins [--check] [DIR]`: bump fetchFromGitHub pins marked
  # "# nup --pins: follow ...". nup runs the checkout's copy instead.
  (writeShellApplication {
    name = "update-pins";
    runtimeInputs = [
      git
      gawk
      gnused
      jq
    ];
    text = builtins.readFile ../scripts/update-pins.sh;
  })
  confetty
]
