{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.mail-mcp;
  tunnel = pkgs.callPackage ../../packages/tunnel-client.nix {};
  mail = pkgs.callPackage ../../packages/mcp-imap.nix {};
  server = pkgs.writeShellScript "purelymail-mcp" ''
    unset CONTROL_PLANE_API_KEY CONTROL_PLANE_TUNNEL_ID
    exec ${mail}/bin/mcp-imap --read-write --no-delete
  '';
in {
  options.services.homelab.mail-mcp.enable =
    lib.mkEnableOption "Purelymail access over OpenAI Secure MCP Tunnel";

  config = lib.mkIf cfg.enable {
    # The tunnel and its stdio child share one account. Anyone allowed to
    # use this tunnel can read and send mail as that account.
    sops.secrets.mail_mcp_env.restartUnits = ["mail-mcp.service"];

    systemd.services.mail-mcp = {
      description = "Purelymail MCP over OpenAI Secure MCP Tunnel";
      wantedBy = ["multi-user.target"];
      wants = ["network-online.target"];
      after = ["network-online.target"];
      environment = {
        IMAP_HOST = "imap.purelymail.com";
        SMTP_HOST = "smtp.purelymail.com";
        SMTP_PORT = "465";
        SMTP_SECURE = "true";
        MCP_IMAP_NOTES_FOLDER = "off";
      };
      serviceConfig = {
        EnvironmentFile = config.sops.secrets.mail_mcp_env.path;
        ExecStart = "${tunnel}/bin/tunnel-client run --health.listen-addr 127.0.0.1:0 --mcp.command command=${server},channel=main";
        Restart = "always";
        RestartSec = 10;
        DynamicUser = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        NoNewPrivileges = true;
        RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
        UMask = "0077";
        MemoryHigh = "512M";
        MemoryMax = "1G";
      };
    };
  };
}
