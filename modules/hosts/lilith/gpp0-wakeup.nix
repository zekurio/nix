{
  # The B550 AORUS ELITE AX V2 firmware leaves the GPP0 PCIe bridge enabled
  # as an ACPI wake source, which breaks suspend. Writing a device name to
  # /proc/acpi/wakeup toggles it rather than disabling it, so only write
  # while it reads enabled; a restart of this unit must not re-enable it.
  systemd.services.disable-gpp0-wakeup = {
    description = "Disable GPP0 as an ACPI wakeup source";
    wantedBy = ["multi-user.target"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      if grep -qE '^GPP0\s.*\*enabled' /proc/acpi/wakeup; then
        echo GPP0 > /proc/acpi/wakeup
      fi
    '';
  };
}
