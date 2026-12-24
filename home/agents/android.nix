{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.agents.android;
  inherit (pkgs.stdenv.hostPlatform) isDarwin isAarch64;

  # The emulator runs only images of the host's own architecture at full
  # speed: x86_64 under KVM, arm64 under Hypervisor.framework on Apple
  # silicon.
  abi =
    if isAarch64
    then "arm64-v8a"
    else "x86_64";

  # Android 16. Pinned instead of following "latest", so a flake.lock bump
  # cannot swap the system image under an existing virtual device.
  platform = "36";
  image = "system-images;android-${platform};google_apis;${abi}";
  avd = "Pixel_9";

  sdk =
    (pkgs.androidenv.composeAndroidPackages {
      # The legacy tools package ships its own avdmanager, which T3 Code
      # reports as an unsupported SDK.
      toolsVersion = null;
      includeCmake = false;
      includeEmulator = true;
      includeSystemImages = true;
      platformVersions = [platform];
      # Android TV too, for the TV apps' virtual devices.
      systemImageTypes = ["google_apis" "android-tv"];
      abiVersions = [abi];
    }).androidsdk;

  # nixpkgs installs the command-line tools under their version number.
  # T3 Code only looks in cmdline-tools/latest, where Android Studio puts
  # them.
  root = pkgs.runCommand "android-sdk-root" {} ''
    mkdir -p "$out/cmdline-tools"
    for entry in ${sdk}/libexec/android-sdk/*; do
      name=$(basename "$entry")
      if [ "$name" = cmdline-tools ]; then
        versions=("$entry"/*)
        if [ "''${#versions[@]}" -ne 1 ] || [ ! -d "''${versions[0]}" ]; then
          echo "Expected a single cmdline-tools version dir, found: ''${versions[*]}" >&2
          exit 1
        fi
        ln -s "''${versions[0]}" "$out/cmdline-tools/latest"
      else
        ln -s "$entry" "$out/$name"
      fi
    done
  '';

  # Android Studio's location on each platform, and the first place T3 Code
  # looks on it.
  sdkDir =
    if isDarwin
    then "Library/Android/sdk"
    else "Android/Sdk";
  sdkHome = "${config.home.homeDirectory}/${sdkDir}";
in {
  options.agents.android.enable =
    lib.mkEnableOption "an Android SDK, emulator and virtual device for T3 Code's Device panel"
    // {
      default = config.agents.enable;
    };

  config = lib.mkIf cfg.enable {
    # T3 Code's desktop app copies only a fixed list of variables from the
    # login shell, and ANDROID_HOME is not on it, so the variable alone would
    # not reach it. The SDK is read-only: sdkmanager and Gradle cannot
    # install packages into it.
    home.file.${sdkDir}.source = root;

    # T3 Code encodes an emulator's screen with ffmpeg's libx264. On Linux
    # the T3 Code package carries it; the Homebrew app on macOS finds it on
    # the login shell's PATH, as it does npm from the CLI packages.
    home.packages = lib.optional isDarwin pkgs.ffmpeg-headless;

    # Gradle has no default location and needs the variable.
    home.sessionVariables.ANDROID_HOME = sdkHome;

    # T3 Code lists virtual devices but does not create them. The device
    # stores its system image as a path relative to the SDK, so it survives
    # a new store path. A failure here must not abort the activation of
    # everything else.
    # avdmanager's launcher finds Java with `which` and checks its version
    # with awk. The activation's PATH has neither.
    # On Linux the emulator needs /dev/kvm to run the x86_64 image.
    home.activation.androidAvd = lib.hm.dag.entryAfter ["writeBoundary"] ''
      if [ ! -e "$HOME/.android/avd/${avd}.ini" ]; then
        if ! run env PATH="${lib.makeBinPath [pkgs.which pkgs.gawk]}:$PATH" \
          ${root}/cmdline-tools/latest/bin/avdmanager create avd \
          --name ${avd} --package ${lib.escapeShellArg image} --device pixel_9 \
          <<< no > /dev/null; then
          warnEcho "Could not create the Android virtual device ${avd}; T3 Code will list no emulator."
        fi
      fi
    '';
  };
}
