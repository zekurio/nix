{
  config,
  inputs,
  lib,
  ...
}: let
  instructions = lib.concatStringsSep "\n" (
    [
      ''
        This machine is managed with Nix. Common tools are already on PATH
        (`fd`, `file`, `gh`, `jq`, `magick`, `python3`, `rg`, `sqlite3`,
        `unzip`, `yq`); check before wrapping them in `nix run`. When a
        command is missing, use `nix run nixpkgs#<pkg> -- <args>` or
        `nix shell nixpkgs#<pkg> -c <cmd>`. In a project with a `flake.nix`,
        `nix develop -c <cmd>` provides its toolchain.

        The login shell is `bash`, so scripts and non-interactive `ssh`
        commands run POSIX bash by default. Interactive human terminals use
        Nushell (`nu`), and `bash` is always available if needed.
        For interactive authentication on macOS, launch Bash explicitly in
        Ghostty so the user can enter credentials directly in the terminal.

        A Nix switch can restart the Codex daemon and interrupt the session.
        If the user authorized a commit and push, finish both before switching.
        Run the switch independently of Codex and save its output and exit
        status. After reconnecting, check the log, exit status, and active
        system generation before retrying.

        `gh` supports `--attach <file>` on `issue` and `pr` `create`, `edit`,
        and `comment` to upload images and videos. Pass `<file>#<alt text>`
        for image alt text; `gh` rewrites matching local paths in the body to
        the uploaded asset and appends unreferenced files.
      ''
    ]
    ++ lib.optional config.agents.browser.enable ''
      For tasks that need the user's logged-in Helium browser or open tabs, use
      the `browse` MCP server.
    ''
    ++ lib.optional config.agents.onePassword.enable ''
      For managing 1Password Developer Environments or mounting `.env` files
      from 1Password, use the `1password` MCP server.
    ''
  );

  # Codex and opencode read skills from ~/.agents/skills, and Antigravity
  # reads ~/.gemini/config/skills; agent-stuff links both. Claude Code only
  # reads ~/.claude/skills. opencode reads both ~/.agents and ~/.claude and
  # logs each skill as a duplicate; the copies are identical, so either wins.
  skills =
    lib.attrNames (lib.filterAttrs (_: type: type == "directory")
      (builtins.readDir "${inputs.agent-stuff}/skills"));
in {
  imports = [inputs.agent-stuff.homeManagerModules.default];

  config = lib.mkIf config.agents.enable {
    programs.agent-stuff.enable = true;

    home.file =
      lib.listToAttrs (map (name:
          lib.nameValuePair ".claude/skills/${name}" {
            source = "${config.programs.agent-stuff.package}/skills/${name}";
          })
        skills)
      // {
        ".claude/CLAUDE.md".text = instructions;
        ".codex/AGENTS.md".text = instructions;
        ".gemini/AGENTS.md".text = instructions;
      };

    xdg.configFile."opencode/AGENTS.md".text = instructions;
  };
}
