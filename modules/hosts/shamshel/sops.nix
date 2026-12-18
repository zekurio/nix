{inputs, ...}: {
  imports = [inputs.sops-nix.nixosModules.sops];

  # The age key is hand-placed during bootstrap (see docs/shamshel.md) and
  # deliberately not generated on the host.
  sops = {
    useSystemdActivation = true;
    defaultSopsFile = ../../../secrets/shamshel.yaml;
    age = {
      keyFile = "/var/lib/sops-nix/key.txt";
      generateKey = false;
      sshKeyPaths = [];
    };
    gnupg.sshKeyPaths = [];
  };
}
