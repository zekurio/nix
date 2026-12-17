{
  lib,
  stdenv,
  importNpmLock,
  nodejs,
  makeWrapper,
  autoPatchelfHook,
  libx11,
  libxi,
  libxtst,
  grim,
  wl-clipboard,
  ydotool,
  python3,
  at-spi2-core,
  gtk3,
  gobject-introspection,
}: let
  packageLock = lib.importJSON ./_computer-use-lock.json;
  package = packageLock.packages."";
  inherit (stdenv.hostPlatform) isLinux;
  python = python3.withPackages (ps: [ps.pygobject3]);
in
  importNpmLock.buildNodeModules {
    inherit nodejs package packageLock;
    derivationArgs = {
      pname = "computer-use-mcp";
      version = package.dependencies."@zavora-ai/computer-use-mcp";
      nativeBuildInputs = [makeWrapper] ++ lib.optionals isLinux [autoPatchelfHook gobject-introspection];
      buildInputs = lib.optionals isLinux [libx11 libxi libxtst stdenv.cc.cc.lib at-spi2-core gtk3];

      # Keep hyprctl from the running system so it matches the compositor.
      postInstall = ''
        makeWrapper ${lib.getExe nodejs} "$out/bin/computer-use-mcp" \
          --add-flags "$out/node_modules/@zavora-ai/computer-use-mcp/dist/launch.js" \
          ${lib.optionalString isLinux ''
          --prefix PATH : ${lib.makeBinPath [grim wl-clipboard ydotool python]}:/run/current-system/sw/bin \
          --prefix GI_TYPELIB_PATH : "$GI_TYPELIB_PATH"
        ''}
      '';

      doInstallCheck = true;
      installCheckPhase = ''
        cd "$out"
        node -e 'const target = process.platform + "-" + process.arch; require("@zavora-ai/computer-use-mcp-" + target + "/computer-use-napi." + target + ".node")'
        ${lib.optionalString isLinux ''
          ${lib.getExe python} -c 'import gi; gi.require_version("Atspi", "2.0"); from gi.repository import Atspi'
        ''}
      '';

      meta = {
        mainProgram = "computer-use-mcp";
        platforms = ["x86_64-linux" "aarch64-darwin"];
        license = lib.licenses.mit;
      };
    };
  }
