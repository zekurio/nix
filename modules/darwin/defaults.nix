{
  system.defaults = {
    NSGlobalDomain = {
      ApplePressAndHoldEnabled = false;
      InitialKeyRepeat = 10;
      KeyRepeat = 1;
      NSAutomaticWindowAnimationsEnabled = false;
      NSWindowResizeTime = 0.001;
    };

    dock = {
      autohide = true;
      autohide-delay = 0.0;
      autohide-time-modifier = 0.0;
      expose-animation-duration = 0.1;
      launchanim = false;
      mineffect = "scale";
      mru-spaces = false;
      show-recents = false;
    };

    # nix-darwin's typed finder module does not expose DisableAllAnimations.
    CustomUserPreferences."com.apple.finder" = {
      DisableAllAnimations = true;
    };
  };
}
