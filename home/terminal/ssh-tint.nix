{
  config,
  lib,
  pkgs,
  ...
}: let
  sshTint = pkgs.writeShellApplication {
    name = "ssh-tint";
    runtimeInputs = [pkgs.coreutils];
    text = ''
      # %C hashes the connection details into a safe shell argument.
      # %f fails during LocalCommand expansion with OpenSSH 10.5.
      [[ -n "''${1:-}" && -w /dev/tty ]] || exit 0
      read -r checksum _ < <(printf '%s' "$1" | cksum)

      # Quantize the hue wheel into 32 tints, with channel offsets 0..24.
      hue=$(( (checksum % 32) * 6 ))
      rising=$(( 24 * (hue % 32) / 32 ))
      falling=$(( 24 - rising ))
      case $(( hue / 32 )) in
        0) offset=(24 "$rising" 0) ;;
        1) offset=("$falling" 24 0) ;;
        2) offset=(0 24 "$rising") ;;
        3) offset=(0 "$falling" 24) ;;
        4) offset=("$rising" 0 24) ;;
        5) offset=(24 0 "$falling") ;;
      esac

      # Tint relative to the real background, since a fixed range can sit on
      # top of the theme's own background and vanish. A dark background
      # lifts by 9..33 and a light one drops by 21..45. Without a reply,
      # assume #161616, which gives the original tints.
      read -r -a base <<< "''${SSH_TINT_BACKGROUND:-}"
      if [[ ''${#base[@]} -ne 3 ]] \
        || ! [[ "''${base[0]}" =~ ^[0-9]+$ && "''${base[1]}" =~ ^[0-9]+$ && "''${base[2]}" =~ ^[0-9]+$ ]]; then
        base=(22 22 22)
      fi
      if (( (299 * base[0] + 587 * base[1] + 114 * base[2]) / 1000 > 127 )); then
        lift=-45
      else
        lift=9
      fi
      rgb=()
      for i in 0 1 2; do
        channel=$(( base[i] + lift + offset[i] ))
        (( channel < 0 )) && channel=0
        (( channel > 255 )) && channel=255
        rgb+=("$channel")
      done
      printf '\033]11;#%02x%02x%02x\007' "''${rgb[@]}" > /dev/tty
    '';
  };

  # OSC 11 ; ? asks for the background, and Ghostty answers with
  # OSC 11 ; rgb:RRRR/GGGG/BBBB terminated by BEL or ST (ESC \). Ask before
  # ssh starts, because ssh owns the TTY by LocalCommand.
  background = pkgs.writeShellApplication {
    name = "terminal-background";
    runtimeInputs = [pkgs.coreutils];
    text = ''
      saved=$(stty -g 2> /dev/null < /dev/tty) || exit 0
      trap 'stty "$saved" < /dev/tty 2> /dev/null || true' EXIT
      stty -echo -icanon < /dev/tty
      printf '\033]11;?\007' > /dev/tty
      reply=
      while IFS= read -r -s -n 1 -t 0.5 ch < /dev/tty; do
        reply+=$ch
        [[ $ch == $'\a' || $reply == *$'\e\\' ]] && break
      done
      pattern='rgb:([0-9a-fA-F]{2})[0-9a-fA-F]*/([0-9a-fA-F]{2})[0-9a-fA-F]*/([0-9a-fA-F]{2})'
      if [[ $reply =~ $pattern ]]; then
        echo "$(( 16#''${BASH_REMATCH[1]} )) $(( 16#''${BASH_REMATCH[2]} )) $(( 16#''${BASH_REMATCH[3]} ))"
      fi
    '';
  };
in {
  # Ghostty only. On kitty the tint clashes with the colours Dux generates.
  programs.nushell.extraConfig = lib.mkIf config.programs.ghostty.enable ''
    def --env --wrapped ssh [...args] {
      let skip_flags = ["-O", "-G", "-V", "-f"]
      if (
        (not $nu.is-interactive)
        or (($env.TERM_PROGRAM? | default "") != "ghostty")
        or ("TMUX" in $env)
        or (not (is-terminal --stdin))
        or (not (is-terminal --stdout))
        or ($args | any {|a| $a in $skip_flags })
      ) {
        ^ssh ...$args
        return
      }

      $env.__ssh_tinted = "1"
      let bg = (^${lib.getExe background} | str trim)
      with-env { SSH_TINT_BACKGROUND: $bg } {
        try {
          # Multiplexed sessions skip LocalCommand, so disable sharing for tint.
          ^ssh -S none -o PermitLocalCommand=yes -o 'LocalCommand=${lib.getExe sshTint} %C' ...$args
        } catch {}
      }
      try { "\u{1b}]111\u{7}" | save --raw --append /dev/tty }
      hide-env -i __ssh_tinted
    }

    # Nushell can abort the wrapper on Ctrl-C. Restore at the next prompt too.
    $env.config.hooks.pre_prompt = (
      $env.config.hooks.pre_prompt
      | append {
          if ("__ssh_tinted" in $env) {
            try { "\u{1b}]111\u{7}" | save --raw --append /dev/tty }
            hide-env -i __ssh_tinted
          }
        }
    )
  '';
}
