let
  asus = "desc:ASUSTek COMPUTER INC XG27AQWMG TCLMTF074235";

  # Shared between SDR and HDR so render.cm_auto_hdr uses the same SDR-in-HDR
  # mapping for overlays as the desktop HDR toggle, and SDR shadows stay
  # consistent with render.cm_sdr_eotf below when switching modes.
  #
  # sdr_min_luminance = 0 keeps SDR black from lifting to 0.2 nits on OLED.
  # sdr_max_luminance = 203 sets SDR white to the BT.2408 reference level
  # while keeping sdrbrightness at 1.0, since sdrbrightness scales PQ code
  # values instead of light and shifts the tone curve.
  sdrMapping = {
    sdr_eotf = "gamma22";
    sdr_min_luminance = 0;
    sdr_max_luminance = 203;
  };
in {
  # The ASUS XG27AQWMG's EDID advertises 10 bits per channel, BT.2020 and
  # SMPTE ST 2084.
  #
  # The desktop runs in SDR with the sRGB preset. Hyprland's "auto" preset
  # would pick "wide" at 10 bits, which signals BT.2020 colorimetry that a
  # monitor in an SDR picture mode may ignore, desaturating everything. For
  # accurate SDR colours, use the monitor's sRGB Cal mode instead.
  # render.cm_auto_hdr, on by default, switches to HDR while a fullscreen
  # window shows HDR content; hdr/default.nix switches the whole desktop.
  #
  # vrr = 3 turns VRR on only for fullscreen windows with the game or video
  # content type, as niri's on-demand VRR did; gaming/workspace.nix marks games. VRR
  # on an OLED desktop flickers as the refresh rate changes.
  #
  # Hyprland matches desc: against the start of "make model serial". Each
  # hl.monitor call has to stay on one line, since DMS reads the file back
  # line by line.
  modules.hyprland.outputs = ''
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
    hl.monitor({ output = "${asus}", mode = "2560x1440@279.961", position = "0x0", scale = 1, vrr = 3, bitdepth = 10 })
  '';

  modules.hdr.outputs.${asus} = {
    sdr =
      sdrMapping
      // {
        cm = "srgb";
      };

    # BT.2020 primaries. "hdredid" would take the EDID's, which Hyprland
    # documents as inaccurate; the monitor clamps BT.2020 itself in HDR.
    # Peak luminance comes from the EDID, which the monitor updates per HDR
    # OSD mode (~603 nits in True Black 500, ~1532 nits in Gaming/Console HDR).
    hdr =
      sdrMapping
      // {
        cm = "hdr";
      };
  };

  # gamma22force also treats windows tagged sRGB as gamma 2.2, so a
  # colour-managed app like Helium matches unmanaged ones. Keep direct_scanout
  # off: scanning out fullscreen Wine Wayland HDR games (such as CONTROL
  # Resonant) directly leaves the display black on launch until compositing
  # is forced.
  modules.hyprland.extraConfig = ''
    hl.config({ render = { cm_sdr_eotf = "gamma22force", direct_scanout = 0 } })
  '';
}
