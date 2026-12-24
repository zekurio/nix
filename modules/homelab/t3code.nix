{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.homelab.t3code;
  user = "zekurio";
  home = config.users.users.${user}.home;
  inherit (config.home-manager.users.${user}.agents) t3code;
  port = 3773;
  domain = "t3.${config.services.homelab.domains.zekurio}";
  localServer = "127.0.0.1:${toString port}";
  # Peer linking tries the destination's direct endpoints before saved routes.
  # Adam binds loopback and Caddy terminates TLS outside T3's discovery.
  # Patch only the server bundle, keeping the packaged dependencies and UI.
  server = pkgs.runCommand "t3code-adam-${t3code.version}" {} ''
    src=${t3code.unwrapped}/libexec/t3code/apps/server
    mkdir -p "$out/dist"
    ln -s "$src"/{node_modules,package.json} "$out/"
    ln -s "$src"/dist/* "$out/dist/"
    cp --remove-destination "$src"/dist/*.mjs "$out/dist/"
    loopback='function resolveBoundEndpoints(e){if(isLoopbackHost(e.host))return[]'
    bundle=$(grep -Fl "$loopback" "$out"/dist/*.mjs)
    substituteInPlace "$bundle" \
      --replace-fail "$loopback" \
        'function resolveBoundEndpoints(e){if(isLoopbackHost(e.host))return[{kind:"lan",httpBaseUrl:"https://adam.${domain}"}]'
    ${lib.getExe pkgs.nodejs_24} "$out/dist/bin.mjs" --version
  '';
  site = name: reverseProxy: {
    domain = name;
    inherit reverseProxy;
  };
in {
  options.services.homelab.t3code.enable = lib.mkEnableOption "T3 Code remote coding server";

  config = lib.mkIf cfg.enable {
    services.homelab.caddy.virtualHosts = {
      # Existing clients are paired to this origin.
      t3code = site domain localServer;
      t3code-adam = site "adam.${domain}" localServer;
      # Each desktop forwards its loopback server to a separate port on Adam.
      t3code-lilith = site "lilith.${domain}" "127.0.0.1:13774";
      t3code-sachiel = site "sachiel.${domain}" "127.0.0.1:13773";
    };

    # Agents need the user's repositories, provider credentials and Git config.
    systemd.services.t3code = {
      description = "T3 Code server";
      wantedBy = ["multi-user.target"];
      # Home Manager's activation writes the agents' settings.
      after = ["network-online.target" "home-manager-${user}.service"];
      wants = ["network-online.target" "home-manager-${user}.service"];
      path =
        t3code.providerPackages
        ++ [
          config.home-manager.users.${user}.home.path
          pkgs.bash
          pkgs.coreutils
          pkgs.nix
        ];
      environment = {
        HOME = home;
        T3CODE_TELEMETRY_ENABLED = "false";
        # Gradle daemons idle for 3 hours by default and keep their Kotlin
        # daemon alive with them. Reparented to PID 1, both stay in this
        # cgroup and hold about 3G of its budget long after the build ends.
        GRADLE_OPTS = "-Dorg.gradle.daemon.idletimeout=600000";
      };
      serviceConfig = {
        ExecStart = "${lib.getExe pkgs.nodejs_24} ${server}/dist/bin.mjs serve --host 127.0.0.1 --port ${toString port}";
        User = user;
        Group = config.users.users.${user}.group;
        WorkingDirectory = home;
        Restart = "on-failure";
        RestartSec = 5;
        UMask = "0077";
        # Everything the agents spawn lands in this cgroup, so a runaway
        # workload cannot fill RAM and swap until the host hangs. There is no
        # MemoryHigh: above it the kernel puts every task in the cgroup to
        # sleep, the server included, and its event loop stalled for minutes
        # while parallel builds sat at the limit. At MemoryMax the kernel
        # kills the largest process instead, which is the build, and
        # OOMPolicy=continue keeps the server and the other threads running.
        # oomd still kills the unit if reclaim stalls it for too long.
        MemoryMax = "8G";
        MemorySwapMax = "2G";
        OOMPolicy = "continue";
        ManagedOOMMemoryPressure = "kill";
        # Keep agent builds below interactive media and ingress when contending.
        CPUWeight = 50;
        IOWeight = 50;
      };
    };

    # Lilith forwards its desktop server through this account
    # (hosts/lilith/apps/t3code-tunnel.nix). Sachiel uses the normal login.
    users.groups.t3-tunnel = {};
    users.users.t3-tunnel = {
      isSystemUser = true;
      group = "t3-tunnel";
      openssh.authorizedKeys.keys = [
        ''from="10.0.0.3",restrict,port-forwarding,permitlisten="127.0.0.1:13774" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEP5eLGLuxQY+ZOMyeNBOqSoEA/LQcD7bmOQmB8uXcFW lilith-t3''
      ];
    };

    # permitlisten restricts reverse forwards only. Block shell sessions,
    # outbound forwards and Unix sockets for this account as well.
    services.openssh.extraConfig = lib.mkAfter ''
      Match User t3-tunnel
        MaxSessions 0
        AllowTcpForwarding remote
        AllowStreamLocalForwarding no
        ClientAliveInterval 15
        ClientAliveCountMax 2
      Match all
    '';
  };
}
