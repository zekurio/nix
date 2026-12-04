{
  config,
  inputs,
  lib,
  ...
}: let
  instructions = lib.concatStringsSep "\n" (
    [
      ''
        This machine is managed with Nix. When a command is missing, use
        `nix run nixpkgs#<pkg> -- <args>` or `nix shell nixpkgs#<pkg> -c <cmd>`.
        In a project with a `flake.nix`, `nix develop -c <cmd>` provides its toolchain.
      ''
    ]
    ++ lib.optional config.agents.browser.headless ''
      For headless web testing, screenshots, and scraping, use `agent-browser`
      (run `agent-browser skills get core` before first use).
    ''
    ++ lib.optional config.agents.browser.personal ''
      For tasks that need the user's logged-in Helium browser or open tabs, use
      the `browse` MCP server instead of `agent-browser`.
    ''
  );

  # opencode reads skills from ~/.agents/skills, and Antigravity reads
  # ~/.gemini/config/skills; agent-stuff links both. Claude Code only reads
  # ~/.claude/skills. opencode reads both ~/.agents and ~/.claude and logs
  # each skill as a duplicate; the copies are identical, so either wins.
  skills =
    lib.attrNames (lib.filterAttrs (_: type: type == "directory")
      (builtins.readDir "${inputs.agent-stuff}/skills"));
in {
  imports = [inputs.agent-stuff.homeManagerModules.default];

  programs.agent-stuff.enable = true;

  home.file =
    lib.listToAttrs (map (name:
      lib.nameValuePair ".claude/skills/${name}" {
        source = "${config.programs.agent-stuff.package}/skills/${name}";
      })
    skills)
    // {
      ".claude/CLAUDE.md".text = instructions;
      ".gemini/AGENTS.md".text = instructions;
    };

  xdg.configFile."opencode/AGENTS.md".text = instructions;
}
