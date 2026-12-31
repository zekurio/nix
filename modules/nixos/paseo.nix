{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}) paseo;
in {
  options.modules.paseo.enable = lib.mkEnableOption "the Paseo user daemon";

  config = lib.mkIf config.modules.paseo.enable {
    users.users.zekurio.linger = true;

    home-manager.users.zekurio = {
      home.packages = [paseo];
      systemd.user.services.paseo = {
        Unit.Description = "Paseo daemon";
        Service = {
          ExecStart = "${lib.getExe paseo} daemon run";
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
