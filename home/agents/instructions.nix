{
  config,
  inputs,
  lib,
  ...
}: let
  # The upstream skills switch also links skills for other clients.
  # Pi discovers the shared skills directory directly.
  skills =
    lib.attrNames (lib.filterAttrs (_: type: type == "directory")
      (builtins.readDir "${inputs.agent-stuff}/skills"));
in {
  imports = [inputs.agent-stuff.homeManagerModules.default];

  options.agents.instructions = lib.mkOption {
    type = lib.types.lines;
    description = "Global instructions for Pi.";
  };

  config = lib.mkIf config.agents.enable {
    # The general part comes before what other modules add.
    agents.instructions = lib.mkBefore ''
      This machine is managed with Nix. Common tools are already on PATH
      (`fd`, `file`, `gh`, `jq`, `magick`, `python3`, `rg`, `sqlite3`,
      `unzip`, `yq`); check before wrapping them in `nix run`. When a
      command is missing, use `nix run nixpkgs#<pkg> -- <args>` or
      `nix shell nixpkgs#<pkg> -c <cmd>`. In a project with a `flake.nix`,
      `nix develop -c <cmd>` provides its toolchain.

      The login shell is `bash`, which also handles non-interactive `ssh`
      commands. Interactive terminals use Nushell (`nu`). Launch commands
      directly when possible. For scripts, explicitly invoke the interpreter
      that matches the script's syntax.

      `gh` supports `--attach <file>` on `issue` and `pr` `create`, `edit`,
      and `comment` to upload images and videos. Pass `<file>#<alt text>`
      for image alt text; `gh` rewrites matching local paths in the body to
      the uploaded asset and appends unreferenced files.
    '';

    home.file =
      {".pi/agent/AGENTS.md".text = config.agents.instructions;}
      // lib.listToAttrs (map (name:
          lib.nameValuePair ".agents/skills/${name}" {
            source = "${config.programs.agent-stuff.package}/skills/${name}";
          })
        skills);
  };
}
