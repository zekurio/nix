{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.gaming;
  system = pkgs.stdenv.hostPlatform.system;
  chaoticPkgs = inputs.chaotic.legacyPackages.${system};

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
        # Chaotic's package has its own steamcompattool output with a real
        # (not symlinked) compatibilitytool.vdf, which current Steam needs.
        extraCompatPackages = [
          chaoticPkgs.proton-cachyos-bin_x86_64_v3
          pkgs.proton-ge-bin
        ];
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
