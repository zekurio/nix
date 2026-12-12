{pkgs, ...}: let
  pack = pkgs.callPackage ../../../minecraft/milltown/_pack.nix {side = "client";};
  profile = pkgs.writeText "mmc-pack.json" (builtins.toJSON {
    formatVersion = 1;
    components = [
      {
        uid = "org.lwjgl3";
        version = "3.4.3";
        dependencyOnly = true;
      }
      {
        uid = "net.minecraft";
        version = pack.dependencies.minecraft;
        important = true;
      }
      {
        uid = "net.neoforged";
        version = pack.dependencies.neoforge;
      }
    ];
  });
  settings = pkgs.writeText "instance.cfg" ''
    [General]
    InstanceType=OneSix
    iconKey=milltown
    name=Milltown ${pack.versionId}
    OverrideMemory=true
    MinMemAlloc=1024
    MaxMemAlloc=6144
  '';
in {
  environment.systemPackages = [pkgs.prismlauncher];
  home-manager.users.zekurio = {
    config,
    lib,
    ...
  }: {
    xdg.dataFile."PrismLauncher/icons/milltown.png".source = ../../../minecraft/milltown/icon.png;

    # Prism rewrites its metadata. Seed each release once and leave saves and local edits alone.
    home.activation.milltown = lib.hm.dag.entryAfter ["writeBoundary"] ''
      instances=${lib.escapeShellArg "${config.xdg.dataHome}/PrismLauncher/instances"}
      target="$instances/Milltown-${pack.versionId}"
      # Instances created before the icon was added may already have a custom one.
      if [ -f "$target/instance.cfg" ]; then
        if ! grep -q '^iconKey=' "$target/instance.cfg"; then
          run sed -i '/^\[General\]$/a iconKey=milltown' "$target/instance.cfg"
        fi
      elif [ ! -e "$target" ] && [ -z "''${DRY_RUN_CMD:-}" ]; then
        mkdir -p "$instances"
        tmp=$(mktemp -d "$instances/.milltown.XXXXXX")
        install -m644 ${profile} "$tmp/mmc-pack.json"
        install -m644 ${settings} "$tmp/instance.cfg"
        cp -r ${pack} "$tmp/.minecraft"
        chmod -R u+w "$tmp"
        mv -T "$tmp" "$target"
      fi
    '';
  };
}
