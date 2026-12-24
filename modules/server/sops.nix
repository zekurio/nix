{
  config,
  inputs,
  ...
}: {
  imports = [inputs.sops-nix.nixosModules.sops];

  # The age key is hand-placed during bootstrap (see docs/nixos.md and
  # docs/shamshel.md) and deliberately not generated on the host.
  sops = {
    # The activation script's unit restart list is deprecated in NixOS 26.11.
    useSystemdActivation = true;
    defaultSopsFile = ../../secrets + "/${config.networking.hostName}.yaml";
    age = {
      keyFile = "/var/lib/sops-nix/key.txt";
      generateKey = false;
      sshKeyPaths = [];
    };
    gnupg.sshKeyPaths = [];
  };
}
