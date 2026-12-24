{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.mediaCleanup;
  mediaShare = config.services.homelab.mediaShare;
  apps = ["radarr" "sonarr"];
  python = pkgs.python3.withPackages (ps: [ps.pycountry]);
  importHook = pkgs.writeShellApplication {
    name = "clean-media-import";
    runtimeInputs = [pkgs.ffmpeg-headless pkgs.mkvtoolnix-cli pkgs.coreutils];
    text = ''
      exec ${lib.getExe python} ${./clean-import.py} "$@"
    '';
  };
  configure = app: let
    # Servarr rejects custom script arguments, so each app gets a wrapper
    # that already knows which API to ask for a rescan.
    appHook = pkgs.writeShellScript "clean-${app}-import" ''
      exec ${lib.getExe cfg.importHook} \
        --api-url ${lib.escapeShellArg "${config.services.homelab.${app}.baseUrl}/api/v3"} "$@"
    '';
  in
    lib.mkIf config.services.homelab.${app}.enable {
      systemd.services.${app} = {
        serviceConfig.TimeoutStartSec = "3min";
        # Configure through the API once it is listening, on every restart.
        postStart = ''
          ${lib.getExe pkgs.python3} ${./configure.py} \
            --app ${app} \
            --url ${lib.escapeShellArg config.services.homelab.${app}.baseUrl} \
            --import-script ${appHook}
        '';
      };
    };
in {
  options.services.homelab.mediaCleanup = {
    enable = lib.mkEnableOption "lossless Radarr and Sonarr import cleanup";
    importHook = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = importHook;
      description = "Import hook and library audit/repair command that keeps original-language, German, English and untagged tracks, skips hardlinked torrent files, and cleans metadata without encoding.";
    };
  };
  config = lib.mkIf cfg.enable (lib.mkMerge (
    [
      {
        assertions = [
          {
            assertion = mediaShare.enable && lib.any (app: config.services.homelab.${app}.enable) apps;
            message = "Media cleanup requires mediaShare and Radarr or Sonarr.";
          }
        ];
        environment.systemPackages = [cfg.importHook];
      }
    ]
    ++ map configure apps
  ));
}
