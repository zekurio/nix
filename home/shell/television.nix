# A plain attribute set, because packages/termux/profile.nix reads it too.
{
  programs.television = {
    enable = true;
    # Nushell integration's Ctrl-R runs `tv nu-history`, which is not in tv's
    # built-in fallback channels without `tv update-channels`.
    channels.nu-history = {
      metadata = {
        name = "nu-history";
        description = "A channel to select from your nu history";
        requirements = ["nu"];
      };
      source = {
        command = "nu -c 'if ($nu.history-path | path exists) { open $nu.history-path | lines | uniq | reverse | to text }'";
        no_sort = true;
        frecency = false;
      };
    };
  };
}
