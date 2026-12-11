# Prebuilt OpenAI Codex CLI from upstream GitHub release tarballs.
# Used when versions.json is ahead of llm-agents' source-built codex package.
{
  lib,
  stdenvNoCC,
  fetchurl,
  installShellFiles,
  versionCheckHook,
  version,
  hashes,
}: let
  targets = {
    x86_64-linux = "x86_64-unknown-linux-musl";
    aarch64-darwin = "aarch64-apple-darwin";
  };
  inherit (stdenvNoCC.hostPlatform) system;
  target = targets.${system} or (throw "codex: unsupported system ${system}");
  hash = hashes.${system} or (throw "codex: missing hash for ${system}");
in
  stdenvNoCC.mkDerivation {
    pname = "codex";
    inherit version;

    src = fetchurl {
      url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-${target}.tar.gz";
      inherit hash;
    };

    dontUnpack = true;
    dontBuild = true;
    # Upstream ships static-pie musl ELFs on Linux and signed Mach-O binaries
    # (plus bundled voice dylibs) on macOS; fixup would strip or invalidate
    # code signatures.
    dontFixup = true;

    nativeBuildInputs = [installShellFiles];

    installPhase = ''
      runHook preInstall

      mkdir -p "$out/libexec/codex" "$out/bin"
      tar -xzf "$src" -C "$out/libexec/codex"

      for bin in codex codex-code-mode-host codex-exec-server; do
        if [ -e "$out/libexec/codex/bin/$bin" ]; then
          chmod 0755 "$out/libexec/codex/bin/$bin"
          ln -s "../libexec/codex/bin/$bin" "$out/bin/$bin"
        fi
      done

      for helper in codex-path/rg codex-resources/bwrap; do
        if [ -e "$out/libexec/codex/$helper" ]; then
          chmod 0755 "$out/libexec/codex/$helper"
        fi
      done

      runHook postInstall
    '';

    postInstall = lib.optionalString (stdenvNoCC.buildPlatform.canExecute stdenvNoCC.hostPlatform) ''
      HOME=$(mktemp -d)
      export HOME
      installShellCompletion --cmd codex \
        --bash <("$out/bin/codex" completion bash) \
        --fish <("$out/bin/codex" completion fish) \
        --zsh <("$out/bin/codex" completion zsh)
    '';

    doInstallCheck = true;
    nativeInstallCheckInputs = [versionCheckHook];

    meta = {
      description = "OpenAI Codex CLI";
      homepage = "https://github.com/openai/codex";
      changelog = "https://github.com/openai/codex/releases/tag/rust-v${version}";
      license = lib.licenses.asl20;
      mainProgram = "codex";
      platforms = builtins.attrNames targets;
    };
  }
