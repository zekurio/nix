{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.milltown;
  pack = pkgs.callPackage ../../../../minecraft/milltown/_pack.nix {side = "server";};
  version = pack.dependencies.neoforge;
  java = "${pkgs.jdk25_headless}/bin/java";
  installer = pkgs.fetchurl {
    url = "https://maven.neoforged.net/releases/net/neoforged/neoforge/${version}/neoforge-${version}-installer.jar";
    sha256 = "59c2e0cc29382afba2935f8314e42d5f4ce8b22b361a7ed27a15cedcd21a7309";
  };
  whitelist = pkgs.writeText "whitelist.json" (builtins.toJSON (lib.mapAttrsToList (name: uuid: {inherit name uuid;}) cfg.players));
  properties = pkgs.writeText "server.properties" ''
    motd=Milltown - Foundry & Freight
    server-ip=${cfg.address}
    server-port=25565
    online-mode=true
    white-list=true
    enforce-whitelist=true
    difficulty=easy
    gamemode=survival
    view-distance=8
    simulation-distance=5
    use-native-transport=false
  '';
in {
  options.services.homelab.milltown = {
    enable = lib.mkEnableOption "Milltown NeoForge server";
    eula = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Accept the Minecraft EULA for this server.";
    };
    address = lib.mkOption {
      type = lib.types.str;
      description = "Tailscale IPv4 address to bind.";
    };
    players = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      description = "Allowed Java profile names mapped to UUIDs.";
    };
  };
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.eula;
        message = "Milltown requires acceptance of the Minecraft EULA.";
      }
    ];
    networking.firewall.interfaces.tailscale0.allowedTCPPorts = [25565];
    users.groups.milltown = {};
    users.users.milltown = {
      isSystemUser = true;
      group = "milltown";
      home = "/var/lib/milltown";
    };
    systemd.services.milltown = {
      description = "Milltown Minecraft server";
      after = ["network-online.target" "tailscaled.service"];
      wants = ["network-online.target"];
      wantedBy = ["multi-user.target"];
      serviceConfig = {
        User = "milltown";
        Group = "milltown";
        StateDirectory = "milltown";
        StateDirectoryMode = "0750";
        WorkingDirectory = "/var/lib/milltown";
        Restart = "on-failure";
        RestartSec = 30;
        TimeoutStartSec = "15min";
        TimeoutStopSec = "2min";
        MemoryMax = "6G";
        PrivateTmp = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        NoNewPrivileges = true;
      };
      preStart = ''
        # NeoForge generates a patched server and a relative classpath for each loader release.
        if [ ! -f "loader-${version}/ready" ]; then
          mkdir -p loader-${version}
          (cd loader-${version} && ${java} -jar ${installer} --installServer)
          test -s loader-${version}/libraries/net/neoforged/neoforge/${version}/unix_args.txt
          touch loader-${version}/ready
        fi
        ln -sfnT loader-${version}/libraries libraries
        ln -sfnT ${pack}/mods mods
        install -m644 ${../../../../minecraft/milltown/server-icon.png} server-icon.png
        install -m600 ${properties} server.properties
        install -m600 ${whitelist} whitelist.json
        echo eula=${lib.boolToString cfg.eula} > eula.txt
      '';
      script = ''
        exec ${java} -Xms1G -Xmx4G @libraries/net/neoforged/neoforge/${version}/unix_args.txt nogui
      '';
    };
  };
}
