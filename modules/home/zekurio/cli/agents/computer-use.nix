{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.agents.computerUse;
  server = pkgs.callPackage ./_computer-use.nix {};
in {
  options.agents.computerUse.enable =
    lib.mkEnableOption "Zavora desktop control over MCP"
    // {
      default = config.agents.desktop || pkgs.stdenv.hostPlatform.isDarwin;
    };

  config = lib.mkIf cfg.enable {
    agents.mcpServers.computer-use.command = lib.getExe server;
  };
}
