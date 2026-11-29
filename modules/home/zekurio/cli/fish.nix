{
  programs = {
    fish = {
      enable = true;
      interactiveShellInit = ''
        set fish_greeting
      '';
      shellAliases = {
        ls = "eza --icons=auto";
        ll = "eza -lah --icons=auto";
        la = "eza -la --icons=auto";
        lt = "eza --tree --icons=auto";
        cat = "bat";
      };
    };

    eza = {
      enable = true;
      # Aliases are hand-maintained in fish above.
      enableFishIntegration = false;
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
