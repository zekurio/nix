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
  # Host links in 0.23.1 omit the device store, so they cannot sign in to
  # Sachiel's invite-only relay. Keep their keys separate from CLI sign-ins
  # under the hosts- prefix that Paseo protects from client file access.
  modules.paseo.package =
    lib.warnIf (paseo.version != "0.23.1")
    "hosts/lilith/apps/paseo.nix: review the host device store override for Paseo ${paseo.version} and remove it once upstream saves host sign-ins."
    (paseo.overrideAttrs (old: {
      postPatch =
        (old.postPatch or "")
        + ''
          substituteInPlace packages/server/src/server/connected-hosts/index.ts \
            --replace-fail '  createHostClient,' '  createHostClient, createFileDeviceKeyStore,' \
            --replace-fail '      hostLink: true,' '      hostLink: true,
            deviceKeyStore: createFileDeviceKeyStore({ paseoHome: join(this.home, "hosts-devices") }),'
        '';
    }));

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
