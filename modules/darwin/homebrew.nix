{
  config,
  inputs,
  lib,
  ...
}: {
  imports = [inputs.nix-homebrew.darwinModules.nix-homebrew];

  nix-homebrew = {
    enable = true;
    autoMigrate = true;
    enableFishIntegration = false;
    user = config.system.primaryUser;
    mutableTaps = false;
    taps = {
      "homebrew/homebrew-core" = inputs.homebrew-core;
      "homebrew/homebrew-cask" = inputs.homebrew-cask;
      "nolight132/homebrew-tap" = inputs.homebrew-tap;
    };
  };

  # nix-homebrew needs a free path for its store symlink. Preserve the old
  # checkout before setup-homebrew checks the prefix, including on migration.
  system.activationScripts.setup-homebrew.text = lib.mkBefore ''
    taps=/opt/homebrew/Library/Taps
    if [[ -d "$taps" && ! -L "$taps" ]]; then
      if [[ -e "$taps.before-nix" || -L "$taps.before-nix" ]]; then
        echo "Cannot migrate Homebrew taps: $taps.before-nix already exists" >&2
        exit 1
      fi
      /bin/mv -n "$taps" "$taps.before-nix"
    fi
  '';

  homebrew = {
    enable = true;
    user = config.system.primaryUser;
    taps = map (name: {
      inherit name;
      trusted = name == "nolight132/homebrew-tap";
    }) (builtins.attrNames config.nix-homebrew.taps);
    caskArgs.appdir = "/Applications";
    global.autoUpdate = false;
    onActivation = {
      # Homebrew holds only what is listed here; zap also removes the app data
      # of anything dropped from the list.
      cleanup = "zap";
      extraEnv.HOMEBREW_NO_ANALYTICS = "1";
      # Keep rebuilds deterministic; upgrade casks deliberately with Homebrew.
      upgrade = false;
    };
  };
}
