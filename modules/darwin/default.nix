{ pkgs, ... }: {
  # This is needed for Determinate Systems Nix.
  nix.enable = false;
  # here go the darwin preferences and config items
  programs.fish.enable = true;
  environment = {
    shells = with pkgs; [ bash zsh fish ];
    systemPackages = [ pkgs.coreutils pkgs.direnv ];
    systemPath = [ "/opt/homebrew/bin" ];
    pathsToLink = [ "/Applications" ];
  };
  nix.settings.trusted-users = [ "root" "piwonka" ];

  # networking stuff for work devdesktop tunnels
  # This got reverted in nix-darwin
  # networking.hosts = {
  #   "127.0.0.1" = ["etdesktop" "armdesktop"];
  # };
  
  # It start complaining at me.
  # Seems related to this:
  # https://github.com/LnL7/nix-darwin/blob/a6746213b138fe7add88b19bafacd446de574ca7/CHANGELOG#L22
  ids.gids.nixbld = 350;
  system.keyboard.enableKeyMapping = true;
  system.keyboard.remapCapsLockToControl = true;
  system.primaryUser = "piwonka";

  # Hack to make pam-reattach work
  environment.etc."pam.d/sudo_local".text = ''
    # Written by nix-darwin
    auth       optional       ${pkgs.pam-reattach}/lib/pam/pam_reattach.so
    auth       sufficient     pam_tid.so
  '';

  system.defaults = {
    finder.AppleShowAllExtensions = true;
    finder.FXPreferredViewStyle = "Nlsv";
    finder._FXShowPosixPathInTitle = true;
    dock.autohide = true;
    NSGlobalDomain.AppleShowAllExtensions = true;
    NSGlobalDomain.InitialKeyRepeat = 15;
    NSGlobalDomain.ApplePressAndHoldEnabled = false;
    NSGlobalDomain.KeyRepeat = 2;
    NSGlobalDomain."com.apple.sound.beep.feedback" = 1;
    SoftwareUpdate.AutomaticallyInstallMacOSUpdates = true;
    trackpad = {
      Clicking = true;
      Dragging = true;
      DragLock = true;
      TrackpadThreeFingerDrag = false;
    };
    CustomUserPreferences = {
      "com.apple.symbolichotkeys" = {
        AppleSymbolicHotKeys = {
          "64" = {
            # Cmd-Space = Spotlight. I don't want it. Raycast instead!
            # Will need to reboot for this to take effect.
            enabled = false;
          };
          "60" = {
            # Input Sources > Select the previous input source : Ctrl + Space
            # Disable it, messes with Emacs
            enabled = false;
          };
          "61" = {
            # Input Sources > Select next source in Input menu : Cmd + Space
            # Disable it, messes with Emacs
            enabled = false;
          };
        };
      };
    };
  };
  system.activationScripts.postActivation.text = ''
    echo "Upgrading all Homebrew packages (including undeclared)..." >&2
    if [ -f "/opt/homebrew/bin/brew" ]; then
      sudo --preserve-env=PATH --user=piwonka --set-home \
        /opt/homebrew/bin/brew upgrade --yes
    fi
  '';

  # backwards compat; don't change
  system.stateVersion = 4;
  homebrew = {
    enable = true;
    # caskArgs.no_quarantine = true;
    global.brewfile = true;
    onActivation.autoUpdate = true;
    onActivation.upgrade = true;
    casks = [
      "1password"
      "1password-cli"
      "claude"
      "domzilla-caffeine"
      "firefox"
      "font-blex-mono-nerd-font"
      "font-jetbrains-mono-nerd-font"
      "font-fira-code-nerd-font"
      "font-zed-mono-nerd-font"
      "font-cascadia-code-nf"
      "ghostty"
      "gram"
      "herdr-app"
      "keyboardcleantool"
      "moonlight"
      "obsidian"
      "raycast"
      "rectangle"
      "roon"
      "transmit"
      "syncthing-app"
      "visual-studio-code"
    ];
    brews = [
      "blueutil"
      "herdr"
      "llvm"
      "mas"
      "rustup"
      "watch"
    ];
    masApps = {
      "1Password for Safari" = 1569813296;
      "Cog" = 1630499622;
      "Infuse" = 1136220934;
      "PCalc" = 403504866;
      "Punktfunk" = 6779991756;
      "Spark Mail" = 6445813049;
      "Stop The Madness Pro" = 6471380298;
      "Todoist" = 585829637;
    };
  };
}
