{
  nixpkgs.hostPlatform = "x86_64-linux";

  boot.initrd.availableKernelModules = [
    "ahci"
    "xhci_pci"
    "virtio_pci"
    "virtio_scsi"
    "sd_mod"
    "sr_mod"
  ];

  # Hetzner Cloud VMs have no bare-metal firmware blobs to load.
  hardware.enableRedistributableFirmware = false;
  services.qemuGuest.enable = true;
}
