{pkgs, ...}: let
  # services.lact.settings uses pkgs.formats.yaml, which quotes numeric Nix
  # attribute keys as strings ('64'). lactd deserializes fan curves into
  # BTreeMap<i32, f32> via serde_norway and rejects string keys at startup.
  # Validate YAML syntax and integer curve keys at build time instead.
  configFile =
    pkgs.runCommand "lact-config.yaml" {
      nativeBuildInputs = [(pkgs.python3.withPackages (p: [p.pyyaml]))];
      content = ''
        version: 7
        daemon:
          log_level: info
          admin_group: wheel
          disable_clocks_cleanup: false
        apply_settings_timer: 5
        gpus:
          1002:73BF-1043:04F6-0000:09:00.0:
            fan_control_enabled: true
            fan_control_settings:
              mode: curve
              temperature_key: junction
              interval_ms: 1000
              # Keep Zero RPM through desktop idle (57-60 C junction), then step
              # straight to 35% (~700 RPM) so the Strix fans start cleanly without
              # low-PWM twitching.
              curve:
                64: 0.0
                66: 0.35
                80: 0.42
                92: 0.55
                102: 0.75
                110: 1.0
              spindown_delay_ms: 8000
              change_threshold: 2
            power_cap: 236.0
            performance_level: manual
            max_core_clock: 2400
            max_memory_clock: 1050
            voltage_offset: -50
            power_profile_mode_index: 0
        current_profile: null
        auto_switch_profiles: false
      '';
      passAsFile = ["content"];
    } ''
      python3 - "$contentPath" <<'PY'
      import sys, yaml
      with open(sys.argv[1], "r", encoding="utf-8") as f:
          data = yaml.safe_load(f)
      for gpu_id, gpu in data.get("gpus", {}).items():
          curve = gpu.get("fan_control_settings", {}).get("curve", {})
          for k, v in curve.items():
              assert type(k) is int, f"{gpu_id}: curve key {k!r} must be int"
              assert isinstance(v, (int, float)) and 0.0 <= v <= 1.0, f"{gpu_id}: invalid speed {v!r}"
      PY
      cp "$contentPath" "$out"
    '';
in {
  # Flip only PP_OVERDRIVE_MASK (0x4000) on top of the kernel's default
  # 0xfff7bfff. NixOS's default 0xfffd7fff clears PP_GFXOFF_MASK (0x8000),
  # raising desktop idle power.
  hardware.amdgpu.overdrive = {
    enable = true;
    ppfeaturemask = "0xfff7ffff";
  };

  services.lact.enable = true;

  environment.etc."lact/config.yaml".source = configFile;

  systemd.services.lactd.restartTriggers = [configFile];
}
