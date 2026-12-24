{
  boot = {
    loader = {
      timeout = 2;
      # Hetzner Cloud x86_64 instances default to BIOS boot on GPT. Disko sets
      # boot.loader.grub.devices from the EF02 partition; efiSupport +
      # efiInstallAsRemovable keep the image bootable if switched to UEFI later.
      grub = {
        enable = true;
        efiSupport = true;
        efiInstallAsRemovable = true;
      };
    };
    initrd.availableKernelModules = [
      "ahci"
      "xhci_pci"
      "virtio_pci"
      "virtio_scsi"
      "sd_mod"
      "sr_mod"
    ];
  };

  # Hetzner Cloud VMs have no bare-metal firmware blobs to load.
  hardware.enableRedistributableFirmware = false;
  services.qemuGuest.enable = true;
}
