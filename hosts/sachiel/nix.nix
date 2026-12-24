{
  config,
  inputs,
  lib,
  ...
}: let
  backgroundService = {
    ProcessType = "Background";
    LowPriorityIO = true;
    LowPriorityBackgroundIO = true;
  };
in {
  imports = [inputs.nix-linux-builder.darwinModules.default];
  services.nix-linux-builder.enable = true;

  nix = {
    daemonIOLowPriority = true;
    # Fanless 16 GB M5 Air (4 Super + 6 Efficiency cores): cap local build
    # parallelism so compiles do not thrash memory compression or heat-soak
    # the chassis.
    settings = {
      max-jobs = 2;
      cores = 4;
    };
  };

  # launchd runs missed StartCalendarInterval jobs as soon as the lid opens,
  # even on battery. Background ProcessType pins maintenance to the Efficiency
  # cores on Apple Silicon and throttles disk I/O.
  launchd.daemons = {
    nix-gc = lib.mkIf config.nix.gc.automatic {
      serviceConfig = backgroundService;
    };
    nix-optimise = lib.mkIf config.nix.optimise.automatic {
      serviceConfig = backgroundService;
    };
  };
}
