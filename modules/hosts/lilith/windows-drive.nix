{
  # S3 resume has hung on every real suspend since the Intenso Windows drive
  # (MAXIO MAP1202, DRAM-less) replaced the Crucial one; it resumed reliably
  # before on the same kernel. NixOS never mounts that drive and Windows boots
  # through its firmware entry, so drop it from the PCI bus and keep the
  # kernel from touching it across suspend. Matches by ID because the bus
  # address and the nvme index both shift between boots.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x1e4b", ATTR{device}=="0x1202", ATTR{remove}="1"
  '';
}
