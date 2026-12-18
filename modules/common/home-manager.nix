# Each platform's user module imports its own Home Manager module.
{
  config,
  inputs,
  lib,
  ...
}: {
  options.modules.homeManager.enable =
    lib.mkEnableOption "the shared zekurio Home Manager profile"
    // {
      default = true;
    };

  config = lib.mkIf config.modules.homeManager.enable {
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      backupFileExtension = "backup";
      extraSpecialArgs = {inherit inputs;};

      users.zekurio.imports = [inputs.self.homeModules.zekurio];
    };
  };
}
