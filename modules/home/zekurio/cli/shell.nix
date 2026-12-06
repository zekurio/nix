{
  config,
  lib,
  ...
}: {
  programs = {
    bash = {
      enable = true;
      shellAliases = {
        ls = "eza --icons=auto";
        ll = "eza -lah --icons=auto";
        la = "eza -la --icons=auto";
        lt = "eza --tree --icons=auto";
        cat = "bat";
      };
      # Run before bash prompt/tool hooks so interactive terminals and SSH
      # sessions exec straight into Nushell without paying bash init cost.
      # Non-interactive commands, `bash -c`, `nix develop`, and explicit
      # `bash` invocations from inside Nushell stay in POSIX bash.
      initExtra = lib.mkBefore ''
        if [[ $- == *i* && -t 0 && -t 1 && "''${TERM:-}" != "dumb" && -z "''${BASH_EXECUTION_STRING:-}" && -z "''${IN_NIX_SHELL:-}" ]]; then
          _parent=$(ps -o comm= -p "$PPID" 2>/dev/null || true)
          _parent="''${_parent##*/}"
          if [[ "''${_parent#-}" != "nu" ]]; then
            exec ${lib.getExe config.programs.nushell.package}
          fi
          unset _parent
        fi
      '';
    };

    nushell = {
      enable = true;
      loadSessionVariables = true;
      settings.show_banner = false;
      # Keep `ls` as Nushell's structured built-in; alias only the eza views.
      shellAliases = {
        ll = "eza -lah --icons=auto";
        la = "eza -la --icons=auto";
        lt = "eza --tree --icons=auto";
        cat = "bat";
      };
    };

    eza = {
      enable = true;
      # Aliases are hand-maintained in bash and nushell above.
      enableBashIntegration = false;
      enableNushellIntegration = false;
    };

    carapace = {
      enable = true;
    };

    zoxide = {
      enable = true;
      options = [
        "--cmd"
        "cd"
      ];
    };
  };
}
