{ pkgs, lib, inputs, ... }:

{
  nix.enable = false;

  # Don't change this when you change package input. Leave it alone.
  home.stateVersion = "25.05";
  programs.home-manager.enable = true;

  # Without this I get lang/local errors on ssh/login
  # https://github.com/nix-community/home-manager/issues/432
  programs.man.enable = false;
  home.extraOutputsToInstall = [ "man" ];

  # specify my home-manager configs
  home.packages = with pkgs; [
    atuin
    awscli2
    btop
    # curl # this was messing up internal websites on my work laptop
    delta
    devenv
    difftastic
    dust
    dysk
    entr
    eternal-terminal
    eza
    fd
    fx
    gh
    git-crypt
    gnugrep
    gnupg
    pass
    helix
    iperf
    jq
    lazygit
    markdown-oxide
    marp-cli
    inputs.mddog.packages.${pkgs.stdenv.hostPlatform.system}.default
    # marksman
    mergiraf
    mermaid-cli
    multitail
    nodejs          # node + npm (also lets `npm i -g` tools install, see below)
    oha
    prettier
    pandoc
    posting
    pv
    ripgrep
    ssm-session-manager-plugin
    television
    tuicr
    # time
    xan
    xh
    yaml-language-server
    yazi
    zellij
    zstd
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [ pkgs.uv ];
  home.sessionVariables = {
    PAGER = "bat --style=plain";
    EDITOR = "hx";
  };

  home.file.".inputrc".source = ./files/inputrc;
  
  xdg.configFile."git/attributes".source = ./files/git/gitattributes;
  
  xdg.configFile."ghostty".source = ./files/ghostty;
  xdg.configFile."lazygit".source = ./files/lazygit;
  xdg.configFile."helix".source = ./files/helix;
  xdg.configFile."zellij".source = ./files/zellij;
  xdg.configFile."yazi".source = ./files/yazi;
  xdg.configFile."nix".source = ./files/nix;
  xdg.configFile."tuicr/config.toml".source = ./files/tuicr/config.toml;
  # herdr needs a real directory to create its socket, and its UI must be able
  # to rewrite config.toml in place — a /nix/store symlink is read-only. So seed
  # a *writable* copy on every switch instead of linking. The repo is the source
  # of truth; tweak in the UI to experiment, then run ./save-herdr-config.sh to
  # pull changes back into the repo and commit.
  home.activation.herdrConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p "$HOME/.config/herdr"
    run cp -f ${./files/herdr/config.toml} "$HOME/.config/herdr/config.toml"
    run chmod u+w "$HOME/.config/herdr/config.toml"
  '';

  # Keep licensed fonts in the user's home, outside the Nix store. Check
  # before launching uv so normal switches need no downloads.
  home.activation.herdrFont = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin
    (lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      (
        # Home Manager's activation PATH omits Homebrew op and macOS curl.
        export PATH="$PATH:/opt/homebrew/bin:/usr/bin"
        run ${pkgs.python3}/bin/python3 ${../../berkeley-mono.py} || {
          echo "Skipping Herdr font setup. Sign in to 1Password, enable CLI integration and switch again." >&2
          exit 0
        }
        fonts="''${HERDR_APP_HOME:-$HOME/.config/herdr-app}/fonts"
        for style in Regular Bold Oblique BoldOblique; do
          if [ ! -s "$fonts/BerkeleyMonoGraph-$style.otf" ]; then
            run ${pkgs.uv}/bin/uv run \
              --python ${pkgs.python3}/bin/python3 --script ${../../patch-herdr-font.py} \
              || echo "Herdr font patch failed. Will retry on the next activation." >&2
            break
          fi
        done
      )
    '');

  # Herdr Desktop edits these files live. Only refresh the tracked preferences,
  # keeping the app's shipped layouts, mods and session state writable and local.
  home.activation.herdrDesktop = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin
    (lib.hm.dag.entryAfter [ "herdrFont" ] ''
      (
        src=${./files/herdr-app}
        dest="''${HERDR_APP_HOME:-$HOME/.config/herdr-app}"
        run mkdir -p "$dest/layouts" "$dest/themes"
        for file in themes/tokyonight-moon.json themes/catppuccin-latte.json settings.json keys.json layouts/main-copy.json; do
          if ! ${pkgs.diffutils}/bin/cmp -s "$src/$file" "$dest/$file"; then
            run ${pkgs.coreutils}/bin/install -m 600 "$src/$file" "$dest/$file"
          fi
        done
      )
    '');

  # Emacs: symlink ONLY the static config files, not the whole directory.
  # ~/.config/emacs must stay a writable real directory because Emacs writes
  # elpa/ (packages), eln-cache/, tree-sitter/ (grammars), auto-save/, backups/,
  # and custom.el into it.  Linking the directory read-only would break all that.
  xdg.configFile."emacs/init.el".source = ./files/emacs/init.el;
  xdg.configFile."emacs/early-init.el".source = ./files/emacs/early-init.el;

  programs.git = {
    enable = true;
  };

  programs.fish = {
    enable = true;
    shellInit = ''
      # End Nix
      # Clear the greeting
      set -g fish_greeting
      fzf_configure_bindings

      # clear LS_COLORS
      set -e LS_COLORS

      # Opt out of Eternal Terminal telemetry b.s.
      set -x ET_NO_TELEMETRY true

      # No direnv timeout warning, I've never found it useful
      set -x DIRENV_WARN_TIMEOUT 0

      # Install `npm i -g` packages under $HOME. The Nix npm's default global
      # prefix lives inside the read-only /nix/store, so global installs there
      # fail; redirect them to a writable home dir and put its bin/ on PATH.
      set -x NPM_CONFIG_PREFIX $HOME/.npm-global
      fish_add_path $HOME/.npm-global/bin

      # I want Option-Backspace to just kill a word
      bind \e\x7F backward-kill-word

      # I want Ctrl-Space to undo
      bind ctrl-space undo

      # sed due to fish not allowing certain bind args anymore
      # https://github.com/atuinsh/atuin/issues/2940
      # Can remove laters
      # Also remove & disown from postexec — causes prompt not to repaint on fish 4.x
      atuin init fish | sed "s/-k up/up/g; s/&>\/dev\/null &/\&>\/dev\/null/; /disown/d" | source
    '';
    functions = {
      # Copy stdin to the local (Mac) clipboard via the OSC 52 escape sequence.
      # Works over SSH through zellij + Ghostty without any local daemon.
      # NB: stdin is piped straight through base64 — wrapping it in a fish
      # command substitution (printf ... (base64)) sends an empty payload,
      # because a substitution does not inherit the function's stdin.
      pbcopy = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        body = ''
          printf '\033]52;c;'
          base64 | tr -d '\n'
          printf '\007'
        '';
      };
      hhf = ''
          # Using fd + a pipe since that will honor .gitignore
          set -l selected_file (fd --type f --strip-cwd-prefix | fzf --height=50% --border=bold)
          if test -n "$selected_file"
            hx "$selected_file"
          end
    '';
      # Render a Markdown file with full table borders using Pandoc and bat.
      # Usage: mdt FILE [WIDTH]   (width defaults to terminal columns)
      mdt = ''
          set -l file $argv[1]
          set -l width $argv[2]
          if test -z "$width"
            # Auto width = terminal columns - 4, capped at 120.
            set width (math (tput cols) - 4)
            test "$width" -gt 120; and set width 120
          end
          pandoc "$file" -f markdown \
            -t "markdown-simple_tables-multiline_tables-pipe_tables+grid_tables" \
            --columns=$width | bat --style=plain --language=markdown
    '';
      awsp = ''
          set -l profile (begin; echo "(none)"; aws configure list-profiles; end | fzf --prompt="AWS Profile> ")
          if test "$profile" = "(none)"
            set -e AWS_PROFILE
            echo "AWS_PROFILE unset"
          else if test -n "$profile"
            set -gx AWS_PROFILE $profile
            echo "AWS_PROFILE=$profile"
          end
    '';
    };
    plugins = [
      { name = "fzf-fish"; src = pkgs.fishPlugins.fzf-fish.src; }
      { name = "autopair"; src = pkgs.fishPlugins.autopair.src; }
      # Need this when using Fish as a default macOS shell in order to pick
      # up ~/.nix-profile/bin
      {
        name = "nix-fish";
        src = pkgs.fetchFromGitHub {
          owner = "kidonng";
          repo = "nix.fish";
          rev = "ad57d970841ae4a24521b5b1a68121cf385ba71e";
          sha256 = "GMV0GyORJ8Tt2S9wTCo2lkkLtetYv0rc19aA5KJbo48=";
        };
      }
    ];
    shellAliases = {
      pwdd = "pwd | pbcopy";
      ls = "eza --group-directories-first --color-scale all --icons=auto";
      ll = "eza -l --git --hyperlink --header --icons=auto --smart-group --time-style=relative --group-directories-first";
      catp = "bat";
      cat = "bat --style=plain";
      catn = "bat --style=plain --wrap=never";
      less = "bat";
      du = "dust";
      gst = "git status";
      gco = "git checkout";
      gb = "git branch";
      gd = "git diff";
      gdt = "git difft";
      glg = "git log";
      utime = "command time"; # use the Linux time cmd, not the fish builtin
      lg = "lazygit -ucd ~/.config/lazygit";
      lz = "lazygit -ucd ~/.config/lazygit";
      zj = "zellij";
      jz = "zellij";
      yy = "yazi";
      hh = "hx";
      ee = "emacs -nw"; # terminal emacs, fresh isolated session each launch
      zz = "zi";
      curll = "curl -o /dev/null -w \"lookup:        %{time_namelookup}\nconnect:       %{time_connect}\nappconnect:    %{time_appconnect}\npretransfer:   %{time_pretransfer}\nredirect:      %{time_redirect}\nstarttransfer: %{time_starttransfer}\ntotal:         %{time_total}\n\"";
      paws = "awsp";
    };
  };
  programs.starship = {
    enable = true;
    enableFishIntegration = true;
    settings = builtins.fromTOML (builtins.readFile ./files/starship.toml);
  };
  programs.bat = {
    enable = true;
    config = { theme = "ansi"; };
  };
  programs.fzf = {
    enable = true;
    # False because I want to use the fzf-fish plugin instead
    enableFishIntegration = false;
  };
  programs.zoxide = { enable = true; };
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
}
