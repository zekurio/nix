{
  # Utility windows that open floating instead of tiled. Electron and Qt apps
  # report their desktop file name as the class on Wayland and their window
  # class under Xwayland, so each match accepts both. gaming-workspace.nix
  # floats Steam and the other game launchers.
  modules.hyprland.extraConfig = ''
    hl.window_rule({ match = { class = [[(?i)^(1password|com\.onepassword\.onepassword)$]] }, float = true })
    hl.window_rule({ match = { class = [[(?i)^(org\.coolercontrol\.)?coolercontrol$]] }, float = true })
    hl.window_rule({ match = { class = [[(?i)^(org\.openrgb\.)?openrgb$]] }, float = true })
  '';
}
