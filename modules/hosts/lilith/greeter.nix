{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.displayManager.dux-greeter;
  inherit (config.home-manager.users.zekurio.home) pointerCursor;
  inherit (config.services.xserver) xkb;
  lua = builtins.toJSON;
  cache = "/var/lib/dms-greeter";

  greeterCache = pkgs.writers.writeBabashkaBin "greeter-cache" {
    makeWrapperArgs = [
      "--prefix"
      "PATH"
      ":"
      (lib.makeBinPath [pkgs.coreutils])
    ];
  } (builtins.readFile ./greeter_cache.bb);

  upstreamCopy = config.systemd.services.greetd.preStart;
  stagedCopy = lib.replaceStrings ["cd ${cache}"] ["cd \"$stage\""] upstreamCopy;

  syncScript = pkgs.writeShellApplication {
    name = "dux-greeter-sync";
    runtimeInputs = [
      pkgs.coreutils
      greeterCache
    ];
    text = ''
      mkdir -p ${lib.escapeShellArg cache}
      stage=$(mktemp -d ${lib.escapeShellArg "${cache}/.sync.XXXXXX"})
      trap 'rm -rf -- "$stage"' EXIT
      (
        set -euo pipefail
        ${stagedCopy}
      )
      greeter-cache promote "$stage" ${lib.escapeShellArg cache}
    '';
  };
in {
  services.displayManager.dux-greeter = {
    enable = true;
    compositor = {
      name = "hyprland";
      # Replaces the greeter's built-in Hyprland config. Keep its monitor
      # rules in sync with the session so both request the same mode.
      customConfig = ''
        hl.env("DMS_RUN_GREETER", "1")
        -- The greeter runs as its own user and cannot use the desktop's ~/.icons.
        hl.env("XCURSOR_PATH", ${lua "${pointerCursor.package}/share/icons"})
        hl.env("XCURSOR_THEME", ${lua pointerCursor.name})
        hl.env("XCURSOR_SIZE", ${lua (toString pointerCursor.size)})
        hl.config({
            cursor = { enable_hyprcursor = false },
            misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
            input = { kb_layout = ${lua xkb.layout}, kb_variant = ${lua xkb.variant}, kb_options = ${lua xkb.options}, numlock_by_default = true },
        })
        ${config.modules.hyprland.outputs}
      '';
    };
    # The background sync reads the desktop's settings from here.
    configHome = config.users.users.zekurio.home;
  };

  assertions = [
    {
      assertion = stagedCopy != upstreamCopy;
      message = "The Dux greeter copy script changed its cache directory. Update modules/hosts/lilith/greeter.nix.";
    }
  ];

  systemd = {
    # The upstream preStart script probes desktop assets, which can be on NFS.
    services.greetd.serviceConfig.ExecStartPre = lib.mkForce [
      "${lib.getExe greeterCache} sanitize ${cache} dms-greeter:dms-greeter"
    ];
    services.dux-greeter-sync = {
      description = "Copy the Dux Shell theme to the greeter";
      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = "20s";
        ExecStart = lib.getExe syncScript;
      };
    };
    timers.dux-greeter-sync = {
      wantedBy = ["timers.target"];
      timerConfig.OnBootSec = "30s";
    };
    paths.dux-greeter-sync = {
      wantedBy = ["multi-user.target"];
      # Path units watch the parent directory, so files that do not exist
      # yet, such as the legacy DankMaterialShell ones, are fine.
      pathConfig.PathChanged = cfg.configFiles;
    };
  };
}
