{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.continuum;
  pack = pkgs.callPackage ../../../minecraft/continuum/_pack.nix {};
  version = pack.neoforge;
  java = "${pkgs.jdk21_headless}/bin/java";
  installer = pkgs.fetchurl {
    url = "https://maven.neoforged.net/releases/net/neoforged/neoforge/${version}/neoforge-${version}-installer.jar";
    sha256 = "6e9da1f350ab34b303ebdec2d446389bd176632d84b61f7ba52eb5a80086c8ff";
  };
  whitelist = pkgs.writeText "whitelist.json" (builtins.toJSON (lib.mapAttrsToList (name: uuid: {inherit name uuid;}) cfg.players));
  properties = pkgs.writeText "server.properties" ''
    motd=FTB Continuum 2
    server-ip=${cfg.address}
    server-port=25565
    online-mode=true
    white-list=true
    enforce-whitelist=true
    difficulty=normal
    allow-flight=true
    spawn-protection=0
    view-distance=8
    simulation-distance=6
    use-native-transport=false
  '';
in {
  options.services.homelab.continuum = {
    enable = lib.mkEnableOption "FTB Continuum 2 NeoForge server";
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
        message = "FTB Continuum 2 requires acceptance of the Minecraft EULA.";
      }
    ];
    networking.firewall.interfaces.tailscale0.allowedTCPPorts = [25565];
    users.groups.continuum = {};
    users.users.continuum = {
      isSystemUser = true;
      group = "continuum";
      home = "/var/lib/continuum";
    };
    systemd.services.continuum = {
      description = "FTB Continuum 2 Minecraft server";
      after = ["network-online.target" "tailscaled.service"];
      wants = ["network-online.target"];
      wantedBy = ["multi-user.target"];
      serviceConfig = {
        User = "continuum";
        Group = "continuum";
        StateDirectory = "continuum";
        StateDirectoryMode = "0750";
        WorkingDirectory = "/var/lib/continuum";
        Restart = "on-failure";
        RestartSec = 30;
        TimeoutStartSec = "15min";
        TimeoutStopSec = "2min";
        MemoryMax = "8G";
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
        # Mods are immutable. NeoForge and KubeJS need writable configs and scripts.
        ln -sfnT ${pack}/common/mods mods
        if [ ! -f .seeded-${pack.version} ]; then
          for item in ${pack}/common/*; do
            if [ "$item" != "${pack}/common/mods" ]; then
              cp -r --no-preserve=mode "$item" .
            fi
          done
          touch .seeded-${pack.version}
        fi
        # FTB's Default Server Properties mod replaces server.properties on first boot.
        install -m600 ${properties} default-server.properties
        install -m600 ${properties} server.properties
        install -m600 ${whitelist} whitelist.json
        echo eula=${lib.boolToString cfg.eula} > eula.txt
      '';
      script = ''
        exec ${java} -Xms1G -Xmx6G @libraries/net/neoforged/neoforge/${version}/unix_args.txt nogui
      '';
    };
  };
}
