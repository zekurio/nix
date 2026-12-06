{
  # Flip only PP_OVERDRIVE_MASK (0x4000) on top of the kernel's default
  # 0xfff7bfff. NixOS's default 0xfffd7fff clears PP_GFXOFF_MASK (0x8000),
  # raising desktop idle power.
  hardware.amdgpu.overdrive = {
    enable = true;
    ppfeaturemask = "0xfff7ffff";
  };

  # Leave services.lact.settings unset while tuning via the GUI; once stable,
  # move /etc/lact/config.yaml into settings so Nix owns it.
  services.lact.enable = true;
}
