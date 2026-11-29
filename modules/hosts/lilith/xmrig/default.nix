{
  config,
  lib,
  pkgs,
  ...
}: let
  username = "zekurio";
  package = pkgs.xmrig-mo;

  # MoneroOcean benchmarks every algorithm and mines whichever pays best,
  # paying out in XMR. xmrig-mo picks one algorithm per process, so CPU and
  # GPU run as separate miners. In one process the CPU's choice, RandomX for
  # XMR, also bound the GPU, which earns next to nothing on it.
  # The address is a Cake Wallet subaddress used only for mining, so the
  # public repo does not expose the main one.
  pool = {
    url = "gulf.moneroocean.stream:20008";
    tls = true;
    user = "89t9rDpSbPPT2SgGX62JTHAVtLmMfkEyrFNS8wyt4DupGPWuPRGFXtxVJmg3KgSRuxTzd7TYTvKnsWzGhJCU2FawQiiMwqH";
    keepalive = true;
    algo = null;
    coin = null;
  };

  miners = {
    cpu = {
      apiPort = 18301;
      settings = {
        cpu = {
          enabled = true;
          huge-pages = true;
        };
        randomx."1gb-pages" = true;
        opencl.enabled = false;
      };
      # No User=, so the CPU miner runs as root: xmrig applies the RandomX
      # MSR mod and reserves huge pages itself, and restores the MSRs when it
      # exits.
      serviceConfig.Nice = 19;
    };
    gpu = {
      apiPort = 18302;
      settings = {
        cpu.enabled = false;
        opencl = {
          enabled = true;
          # xmrig dlopens the loader by bare name, which is not on any
          # library path here. ocl-icd finds the ROCm ICD under
          # /run/opengl-driver.
          loader = "${pkgs.ocl-icd}/lib/libOpenCL.so";
        };
      };
      serviceConfig = {
        DynamicUser = true;
        SupplementaryGroups = ["render" "video"];
        # The thread feeding the GPU needs little CPU time but stalls the
        # card when the CPU miner's 16 threads crowd it out at equal nice.
        Nice = 10;
      };
    };
  };

  helper = pkgs.writers.writeBabashkaBin "xmrig-helper" {
    makeWrapperArgs = [
      "--prefix"
      "PATH"
      ":"
      (lib.makeBinPath [config.systemd.package])
    ];
  } (builtins.readFile ./xmrig.bb);

  mkService = name: miner: let
    unit = "xmrig-${name}";
    configFile = (pkgs.formats.json {}).generate "${unit}.json" (miner.settings
      // {
        autosave = true;
        colors = false;
        donate-level = 0;
        # Read-only status for the Dux plugin. restricted rejects every
        # request that would change the miner.
        http = {
          enabled = true;
          host = "127.0.0.1";
          port = miner.apiPort;
          restricted = true;
        };
        # MoneroOcean takes the password as the worker name.
        pools = [(pool // {pass = "lilith-${name}";})];
      });
    stateConfig = "/var/lib/${unit}/config.json";
  in
    lib.nameValuePair unit {
      description = "XMRig ${lib.toUpper name} miner for MoneroOcean";
      wantedBy = ["xmrig.target"];
      partOf = ["xmrig.target"];
      wants = ["network-online.target"];
      after = ["network-online.target"];
      serviceConfig =
        {
          StateDirectory = unit;
          # xmrig writes its OpenCL kernel cache to ./.cache.
          WorkingDirectory = "/var/lib/${unit}";
          Environment = "HOME=/var/lib/${unit}";
          # Regenerate config from Nix while preserving calibrated "algo-perf".
          ExecStartPre = "${lib.getExe helper} prepare-config ${configFile} ${stateConfig}";
          ExecStart = "${lib.getExe package} --config=${stateConfig}";
          Restart = "on-failure";
          RestartSec = 30;
        }
        // miner.serviceConfig;
    };

  units = map (name: "xmrig-${name}.service") (lib.attrNames miners);

  # Thin shims in the system profile keep the Dux plugin's command paths stable
  # across rebuilds while delegating all logic to xmrig-helper.
  statusScript = pkgs.writeShellApplication {
    name = "xmrig-status";
    text = ''exec ${lib.getExe helper} status "$@"'';
  };

  controlScript = pkgs.writeShellApplication {
    name = "xmrig-control";
    text = ''exec ${lib.getExe helper} control "$@"'';
  };

  duxPlugin = pkgs.callPackage ./_dux-plugin.nix {
    settings = {
      miners =
        lib.mapAttrsToList (name: miner: {
          id = name;
          label = lib.toUpper name;
          inherit (miner) apiPort;
        })
        miners;
      # The shell reads this file once and keeps it until it restarts;
      # reloading the plugin does not read it again. A store path here would
      # leave a running shell on the old script after every rebuild that
      # changes one, so the scripts are named through the system profile,
      # where a switch replaces them.
      status = "/run/current-system/sw/bin/xmrig-status";
      control = "/run/current-system/sw/bin/xmrig-control";
      poolApi = "https://api.moneroocean.stream";
      address = pool.user;
    };
  };
in {
  hardware.cpu.x86.msr.enable = true;
  hardware.amdgpu.opencl.enable = true;

  # A control center tile, bar pill and popout for the miners. Dux loads it
  # once it is turned on under Settings, Plugins, but the pill and the tile
  # still have to be added by hand in the bar and control center editors.
  # The tile, a right-click on the pill and the popout's "All miners" row
  # each start or stop both miners at once.
  programs.dux-shell.plugins.XmrigControl.src = duxPlugin;
  environment.systemPackages = [statusScript controlScript];

  # Starts and stops both miners at once. Nothing wants it, so the miners
  # stay off after boot until started from Dux or `systemctl start`.
  systemd.targets.xmrig.description = "XMRig miners";
  systemd.services = lib.mapAttrs' mkService miners;

  programs.gamemode.settings.custom = {
    start = ["${lib.getExe helper} gamemode-start"];
    end = ["${lib.getExe helper} gamemode-end"];
  };

  # gamemode's scripts run as the session user, which may only start and
  # stop the miners.
  security.polkit.extraConfig = ''
    polkit.addRule(function (action, subject) {
      var units = ${builtins.toJSON (units ++ ["xmrig.target"])};
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          units.indexOf(action.lookup("unit")) >= 0 &&
          subject.user == "${username}") {
        var verb = action.lookup("verb");
        if (verb == "start" || verb == "stop") {
          return polkit.Result.YES;
        }
      }
    });
  '';
}
