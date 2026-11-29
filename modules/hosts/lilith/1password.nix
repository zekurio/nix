let
  username = "zekurio";
in {
  programs._1password-gui = {
    enable = true;
    polkitPolicyOwners = [username];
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
