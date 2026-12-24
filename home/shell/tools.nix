{
  programs = {
    bat = {
      enable = true;
      # The ansi theme prints with the terminal's palette instead of fixed
      # colours, so it follows the terminal's theme and the SSH tint.
      config.theme = "ansi";
    };

    btop = {
      enable = true;
      # The TTY theme draws with the terminal's 16 colours. Without its own
      # background, the SSH tint shows through.
      settings = {
        proc_per_core = true;
        color_theme = "TTY";
        theme_background = false;
      };
    };

    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };

    tealdeer = {
      enable = true;
      settings.updates.auto_update = true;
    };
  };
}
