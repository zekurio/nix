{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.bramble;
  pack = pkgs.callPackage ../../../../minecraft/bramble/_pack.nix {side = "server";};
  version = pack.dependencies.neoforge;
  java = "${pkgs.jdk25_headless}/bin/java";
  installer = pkgs.fetchurl {
    url = "https://maven.neoforged.net/releases/net/neoforged/neoforge/${version}/neoforge-${version}-installer.jar";
    sha256 = "59c2e0cc29382afba2935f8314e42d5f4ce8b22b361a7ed27a15cedcd21a7309";
  };
  whitelist = pkgs.writeText "whitelist.json" (builtins.toJSON (lib.mapAttrsToList (name: uuid: {inherit name uuid;}) cfg.players));
  properties = pkgs.writeText "server.properties" ''
    motd=Bramble
    server-ip=${cfg.address}
    server-port=25565
    online-mode=true
    white-list=true
    enforce-whitelist=true
    difficulty=easy
    gamemode=survival
    view-distance=${toString cfg.viewDistance}
    simulation-distance=${toString cfg.simulationDistance}
    use-native-transport=false
  '';
  chunkyConfig = pkgs.writeText "chunky-config.json" (builtins.toJSON {
    version = 2;
    language = "en";
    continueOnRestart = cfg.pregenRadius > 0;
    forceLoadExistingChunks = false;
    silent = false;
    updateInterval = 30;
    playerPauseCount = 1;
  });
  overworldTask = pkgs.writeText "overworld.properties" ''
    world=minecraft:overworld
    cancelled=false
    center-x=0
    center-z=0
    radius=${toString cfg.pregenRadius}
    shape=square
    pattern=concentric
    chunks=0
    time=0
  '';
in {
  options.services.homelab.bramble = {
    enable = lib.mkEnableOption "Bramble NeoForge server";
    eula = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Accept the Minecraft EULA for this server.";
    };
    address = lib.mkOption {
      type = lib.types.str;
      description = "Private IPv4 address to bind.";
    };
    players = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      description = "Allowed Java profile names mapped to UUIDs.";
    };
    viewDistance = lib.mkOption {
      type = lib.types.ints.between 3 32;
      default = 12;
      description = "Chunk view distance sent to players.";
    };
    simulationDistance = lib.mkOption {
      type = lib.types.ints.between 3 32;
      default = 10;
      description = "Chunk simulation distance for ticking entities and farms.";
    };
    pregenRadius = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 2500;
      description = "Overworld radius in blocks to pregenerate with Chunky while empty. Set to 0 to disable.";
    };
  };
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.eula;
        message = "Bramble requires acceptance of the Minecraft EULA.";
      }
    ];
    # Adam also serves public traffic on this interface. Only accept game
    # connections from the home LAN and retain the player whitelist.
    networking.firewall.extraCommands = ''
      iptables -A nixos-fw -s 10.0.0.0/24 -d ${cfg.address} -p tcp --dport 25565 -j nixos-fw-accept
    '';
    users.groups.bramble = {};
    users.users.bramble = {
      isSystemUser = true;
      group = "bramble";
      home = "/var/lib/bramble";
    };
    systemd.services.bramble = {
      description = "Bramble Minecraft server";
      after = ["network-online.target"];
      wants = ["network-online.target"];
      wantedBy = ["multi-user.target"];
      serviceConfig = {
        User = "bramble";
        Group = "bramble";
        StateDirectory = "bramble";
        StateDirectoryMode = "0750";
        WorkingDirectory = "/var/lib/bramble";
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
        install -m644 ${../../../../minecraft/bramble/server-icon.png} server-icon.png
        install -m600 ${properties} server.properties
        install -m600 ${whitelist} whitelist.json
        install -Dm644 ${chunkyConfig} config/chunky/config.json
        ${lib.optionalString (cfg.pregenRadius > 0) ''
          # Seed the Overworld pregeneration task once so restarts preserve Chunky progress.
          if [ ! -f config/chunky/tasks/minecraft/overworld.properties ]; then
            install -Dm644 ${overworldTask} config/chunky/tasks/minecraft/overworld.properties
          fi
        ''}
        echo eula=${lib.boolToString cfg.eula} > eula.txt
      '';
      script = ''
        exec ${java} -Xms1G -Xmx4G @libraries/net/neoforged/neoforge/${version}/unix_args.txt nogui
      '';
    };
  };
}
