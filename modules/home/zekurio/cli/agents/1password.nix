{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.agents.onePassword;
  inherit (pkgs.stdenv.hostPlatform) isDarwin;

  # Absolute paths bypass interactive shell PATH differences under GUI
  # launches: on Linux the setgid wrapper that satisfies 1Password's
  # SO_PEERCRED check, on macOS the binary inside the Homebrew cask.
  mcpExe =
    if isDarwin
    then "/Applications/1Password.app/Contents/MacOS/1password-mcp"
    else "/run/wrappers/bin/1password-mcp";
in {
  options.agents.onePassword.enable =
    lib.mkEnableOption "1Password Environments MCP server"
    // {
      default = config.agents.desktop || isDarwin;
    };

  config = lib.mkIf cfg.enable {
    agents.mcpServers."1password".command = mcpExe;
  };
}
