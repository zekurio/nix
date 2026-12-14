{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.gaming;

  heroic = pkgs.heroic.override {
    extraPkgs = pkgs':
      with pkgs'; [
        gamemode
        mangohud
      ];
  };
in {
  options.modules.gaming.enable = lib.mkEnableOption "the desktop gaming stack";

  config = lib.mkIf cfg.enable {
    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };

    programs = {
      steam = {
        enable = true;
        extraPackages = [pkgs.mangohud];
        protontricks.enable = true;
      };
      gamemode.enable = true;
      gamescope = {
        enable = true;
        capSysNice = true;
      };
    };

    environment.systemPackages = [
      pkgs.faugus-launcher
      heroic
      pkgs.mangohud
      pkgs.r2modman
    ];

    users.users.zekurio.extraGroups = ["gamemode"];

    home-manager.users.zekurio = {
      # Symlink compatibility tools into Steam's compatibilitytools.d rather
      # than using programs.steam.extraCompatPackages, which only sets
      # STEAM_EXTRA_COMPAT_TOOLS_PATHS in Steam's wrapper and is invisible to
      # Heroic and Faugus Launcher. Name CachyOS Proton-CachyOS-SLR because
      # Faugus migrates an exact "Proton-CachyOS" runner to its non-existent
      # /usr/share system path.
      xdg.dataFile = {
        "Steam/compatibilitytools.d/GE-Proton".source = pkgs.proton-ge-bin.steamcompattool;
        "Steam/compatibilitytools.d/Proton-CachyOS-SLR".source = pkgs.proton-cachyos-bin.steamcompattool;
      };

      programs.mangohud = {
        enable = true;
        enableSessionWide = false;
        settings = {
          cpu_mhz = true;
          cpu_power = true;
          cpu_temp = true;
          frametime = true;
          gamemode = true;
          gpu_core_clock = true;
          gpu_fan = true;
          gpu_junction_temp = true;
          gpu_mem_clock = true;
          gpu_mem_temp = true;
          gpu_power = true;
          gpu_temp = true;
          gpu_voltage = true;
          ram = true;
          throttling_status = true;
          vram = true;
          winesync = true;
        };
      };
    };
  };
}
