{
  config,
  lib,
  pkgs,
  ...
}: {
  # Claude Code, Codex and opencode are T3 Code's agents here. The opencode
  # driver ships disabled; pi's entry comes out with pi.
  # T3 Code updates a provider with the provider's own updater, which would
  # install a copy beside the Nix build. With update checks off, T3 Code
  # never reports a provider as outdated, and flake.lock moves the CLIs
  # instead.
  # The server rewrites settings.json when settings change in its UI, so
  # merge the keys in instead of owning the file as a read-only symlink.
  # opencode asks for every shell command in every mode below Full access, and
  # MCP-launched threads inherit the caller's mode, so pin the default. A
  # project default set in T3 still overrides this.
  # llm-agents names OpenCode 2's binary opencode2, and T3 Code runs
  # `opencode` unless the instance names another binary.
  home.activation.t3codeSettings = lib.hm.dag.entryAfter ["writeBoundary"] ''
    f="$HOME/.t3/userdata/settings.json"
    run mkdir -p "$(dirname "$f")"
    [ -s "$f" ] || run sh -c 'echo "{}" > "$1"' _ "$f"
    tmp=$(mktemp)
    ${lib.getExe pkgs.jq} '. * {
      enableProviderUpdateChecks: false,
      defaultRuntimeMode: "full-access",
      providerInstances: {
        codex: {driver: "codex", enabled: true},
        claudeAgent: {driver: "claudeAgent", enabled: true},
        opencode: {driver: "opencode", enabled: true, config: {binaryPath: "opencode2"}}
      }
    } | del(.providerInstances.pi)' "$f" > "$tmp" && run mv "$tmp" "$f"
  '';

  # The desktop app's own server is reachable from the tailnet at
  # https://<host>.<tailnet>.ts.net. The app runs `tailscale serve` as the
  # user, which needs Tailscale operator rights on Linux. Network exposure
  # binds 0.0.0.0, and the host firewall keeps that port closed elsewhere.
  home.activation.t3codeDesktopSettings = lib.mkIf config.agents.desktop (
    lib.hm.dag.entryAfter ["writeBoundary"] ''
      f="$HOME/.t3/userdata/desktop-settings.json"
      run mkdir -p "$(dirname "$f")"
      [ -s "$f" ] || run sh -c 'echo "{}" > "$1"' _ "$f"
      tmp=$(mktemp)
      ${lib.getExe pkgs.jq} '. * {
        serverExposureMode: "network-accessible",
        tailscaleServeEnabled: true
      }' "$f" > "$tmp" && run mv "$tmp" "$f"
    ''
  );
}
