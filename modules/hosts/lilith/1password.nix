{
  config,
  lib,
  options,
  ...
}: let
  username = "zekurio";

  # 1Password's desktop IPC relay verifies connecting MCP peers via SO_PEERCRED
  # and requires effective GID = `onepassword-mcp` with GID >= 1000. Upstream
  # nixpkgs does not wrap share/1password/1password-mcp yet (NixOS/nixpkgs#565408).
  upstreamHasMcp =
    (options.programs._1password-gui ? mcpServer)
    || (config.ids.gids ? onepassword-mcp);
in {
  programs._1password.enable = true;

  programs._1password-gui = {
    enable = true;
    polkitPolicyOwners = [username];
  };

  # Matches NixOS/nixpkgs#565408 (next after onepassword=31001 and
  # onepassword-cli=31002).
  users.groups.onepassword-mcp.gid =
    lib.warnIf upstreamHasMcp
    "modules/hosts/lilith/1password.nix: nixpkgs now manages the onepassword-mcp group and 1password-mcp wrapper; drop this workaround."
    31003;

  security.wrappers."1password-mcp" = {
    source = "${config.programs._1password-gui.package}/share/1password/1password-mcp";
    owner = "root";
    group = "onepassword-mcp";
    setuid = false;
    setgid = true;
  };

  # Permit 1Password's browser integration to connect to Helium.
  environment.etc."1password/custom_allowed_browsers" = {
    # 1Password ignores this allowlist unless only root can modify it and it
    # has the exact mode its browser verifier expects.
    mode = "0755";
    text = ''
      helium
    '';
  };

  home-manager.users.${username} = {config, ...}: {
    ssh.onePasswordItem = "zekurio@lilith";

    # 1Password only installs its native-messaging manifest for known
    # Chromium variants; Helium uses its own profile directory.
    home.file.".config/net.imput.helium/NativeMessagingHosts/com.1password.1password.json" = {
      force = true;
      source =
        config.lib.file.mkOutOfStoreSymlink
        "${config.home.homeDirectory}/.config/chromium/NativeMessagingHosts/com.1password.1password.json";
    };
  };
}
