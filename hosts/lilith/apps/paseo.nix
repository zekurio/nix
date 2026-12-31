{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}) paseo;
  # Override the desktop function's arguments so Electron's package.json
  # gets the daemon version too. overrideAttrs only changes the derivation.
  desktop = pkgs.paseo.passthru.desktop;
in {
  # Desktop attaches to the running user service and leaves it running on quit.
  # Use the daemon's source so both sides support the same plugin API.
  environment.systemPackages = lib.mkIf config.modules.paseo.enable [
    (lib.warnIf (lib.versionAtLeast desktop.version paseo.version)
      "hosts/lilith/apps/paseo.nix: paseo-desktop ${desktop.version} has caught up with paseo ${paseo.version}; drop the desktop override."
      (desktop.override {
        inherit (paseo) version src npmDeps;
      }))
  ];
}
