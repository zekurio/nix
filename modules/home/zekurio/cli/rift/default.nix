{pkgs, ...}: let
  rift = pkgs.callPackage ./_package.nix {};
in {
  home.packages = [
    rift
  ];

  # Rift generates this per-workspace identity marker. Keep .rift.toml
  # visible because it contains optional, repository-owned postcreate hooks.
  programs.git.ignores = [".rift"];

  # Upstream only emits shell integration for Bash, Zsh, and Nushell.
  programs.fish.functions.rift = {
    description = "Manage copy-on-write workspaces";
    body = ''
      # Do not capture stdout on help flags, which would try to `cd` into help text.
      if contains -- -h $argv; or contains -- --help $argv
        command rift $argv
        return $status
      end

      set -l subcommand
      for arg in $argv
        if not string match -q -- '-*' $arg
          set subcommand $arg
          break
        end
      end

      switch $subcommand
        case init create remove
          set -l rift_cwd (command rift --shell-cwd $argv | string collect)
          or return $status
          set rift_cwd (string trim -- $rift_cwd)
          if test -n "$rift_cwd"
            builtin cd -- "$rift_cwd"
            or return $status
          end
        case '*'
          command rift $argv
      end
    '';
  };
}
