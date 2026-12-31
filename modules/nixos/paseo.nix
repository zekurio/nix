{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.paseo;
in {
  options.modules.paseo = {
    enable = lib.mkEnableOption "the Paseo user daemon";
    package = lib.mkOption {
      type = lib.types.package;
      default = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.paseo;
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.zekurio.linger = true;

    home-manager.users.zekurio = {
      home.packages = [cfg.package];
      systemd.user.services.paseo = {
        Unit.Description = "Paseo daemon";
        Service = {
          ExecStart = "${lib.getExe cfg.package} daemon run";
          Environment = [
            "PASEO_LISTEN=127.0.0.1:6767"
            "PASEO_RELAY_ENABLED=true"
          ];
          Restart = "on-failure";
          RestartSec = 5;
        };
        Install.WantedBy = ["default.target"];
      };
    };
  };
}
