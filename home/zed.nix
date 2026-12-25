let
  sidebarWidth = 360;
in {
  # Config only; the binary comes from the host.
  programs.zed-editor = {
    enable = true;
    package = null;
    userSettings = {
      git_panel.default_width = sidebarWidth;
      project_panel.default_width = sidebarWidth;
      outline_panel.default_width = sidebarWidth;
      collaboration_panel.default_width = sidebarWidth;

      agent = {
        # Proportional sizing shrinks the conversation when the threads sidebar opens.
        flexible = false;
        default_width = 480;
      };
      lsp.nil.settings.nil.nix.flake.autoArchive = true;
    };
    extensions = [
      "astro"
      "dockerfile"
      "git-firefly"
      "html"
      "java"
      "kotlin"
      "log"
      "make"
      "nix"
      "qml"
      "sql"
      "toml"
      "xml"
    ];
  };
}
