{
  lib,
  pkgs,
  ...
}: let
  pack = pkgs.callPackage ../../../minecraft/bramble/_pack.nix {side = "client";};
  manifest = pkgs.writeText "bramble-manifest" (lib.concatMapStrings (path: "${path}\n") pack.paths);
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
    iconKey=bramble
    name=Bramble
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
    xdg.dataFile."PrismLauncher/icons/bramble.png".source = ../../../minecraft/bramble/icon.png;

    # Keep one Bramble instance across pack updates so options, saves, server lists, and
    # mod configs survive version bumps. Only pack-managed files and loader versions sync.
    home.activation.bramble = lib.hm.dag.entryAfter ["writeBoundary"] ''
      instances=${lib.escapeShellArg "${config.xdg.dataHome}/PrismLauncher/instances"}
      target="$instances/Bramble"

      if [ -z "''${DRY_RUN_CMD:-}" ]; then
        if [ ! -e "$target" ]; then
          mkdir -p "$instances"
          tmp=$(mktemp -d "$instances/.bramble.XXXXXX")
          install -m644 ${profile} "$tmp/mmc-pack.json"
          install -m644 ${settings} "$tmp/instance.cfg"
          mkdir -p "$tmp/.minecraft"
          cp -r --no-preserve=mode ${pack}/. "$tmp/.minecraft/"
          install -m644 ${manifest} "$tmp/.bramble-manifest"
          printf '%s\n' ${lib.escapeShellArg "${pack}"} > "$tmp/.bramble-pack"
          printf '%s\n' ${lib.escapeShellArg "${profile}"} > "$tmp/.bramble-profile"
          mv -T "$tmp" "$target"
        elif [ -d "$target" ]; then
          if [ "$(cat "$target/.bramble-profile" 2>/dev/null || true)" != ${lib.escapeShellArg "${profile}"} ]; then
            install -m644 ${profile} "$target/mmc-pack.json"
            printf '%s\n' ${lib.escapeShellArg "${profile}"} > "$target/.bramble-profile"
          fi

          if [ "$(cat "$target/.bramble-pack" 2>/dev/null || true)" != ${lib.escapeShellArg "${pack}"} ]; then
            if [ -f "$target/.bramble-manifest" ]; then
              while IFS= read -r rel; do
                [ -n "$rel" ] || continue
                rm -f "$target/.minecraft/$rel" "$target/.minecraft/$rel.disabled"
              done < <(${pkgs.gnugrep}/bin/grep -Fxvf ${manifest} "$target/.bramble-manifest" || true)
            fi

            while IFS= read -r rel; do
              [ -n "$rel" ] || continue
              src="${pack}/$rel"
              dst="$target/.minecraft/$rel"
              if [ ! -e "$dst" ] || ! ${pkgs.diffutils}/bin/cmp -s "$src" "$dst"; then
                install -Dm644 "$src" "$dst"
              fi
            done < ${manifest}

            install -m644 ${manifest} "$target/.bramble-manifest"
            printf '%s\n' ${lib.escapeShellArg "${pack}"} > "$target/.bramble-pack"
          fi
        fi
      fi
    '';
  };
}
