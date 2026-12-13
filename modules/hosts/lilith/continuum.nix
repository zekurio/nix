{pkgs, ...}: let
  pack = pkgs.callPackage ../../../minecraft/continuum/_pack.nix {};
  profile = pkgs.writeText "mmc-pack.json" (builtins.toJSON {
    formatVersion = 1;
    components = [
      {
        uid = "net.minecraft";
        version = pack.minecraft;
        important = true;
      }
      {
        uid = "net.neoforged";
        version = pack.neoforge;
      }
    ];
  });
  settings = pkgs.writeText "instance.cfg" ''
    [General]
    InstanceType=OneSix
    name=FTB Continuum 2 ${pack.version}
    OverrideMemory=true
    MinMemAlloc=1024
    MaxMemAlloc=8192
  '';
in {
  environment.systemPackages = [pkgs.prismlauncher];
  home-manager.users.zekurio = {
    config,
    lib,
    ...
  }: {
    # Prism rewrites its metadata. Seed each release once and leave saves and local edits alone.
    home.activation.continuum = lib.hm.dag.entryAfter ["writeBoundary"] ''
      instances=${lib.escapeShellArg "${config.xdg.dataHome}/PrismLauncher/instances"}
      target="$instances/FTB-Continuum-2-${pack.version}"
      if [ ! -e "$target" ] && [ -z "''${DRY_RUN_CMD:-}" ]; then
        mkdir -p "$instances"
        tmp=$(mktemp -d "$instances/.continuum.XXXXXX")
        install -m644 ${profile} "$tmp/mmc-pack.json"
        install -m644 ${settings} "$tmp/instance.cfg"
        mkdir "$tmp/.minecraft"
        cp -r --no-preserve=mode ${pack}/common/. ${pack}/client/. "$tmp/.minecraft/"
        mv -T "$tmp" "$target"
      fi
    '';
  };
}
