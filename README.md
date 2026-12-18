# Piwonka Flakes

A Nix flake configuration for managing development environments across macOS and Linux systems using nix-darwin and home-manager.

## Overview

This flake provides declarative system and user environment configurations for multiple platforms and use cases. It's inspired by [zmre/mac-nix-simple-example](https://github.com/zmre/mac-nix-simple-example) and supports both macOS (via nix-darwin) and Linux (via standalone home-manager).

## Configurations

### Darwin Configurations (macOS)

#### `darwinConfigurations.mac`
- **Platform**: Apple Silicon macOS (aarch64-darwin)
- **User**: piwonka
- **Purpose**: Personal macOS setup
- **Modules**: 
  - `./modules/darwin` - System-level macOS configuration
  - `./modules/home-manager` - Base home-manager configuration
  - `./modules/home-manager/mac-home` - Personal macOS home configuration

#### `darwinConfigurations.mac-work`
- **Platform**: Apple Silicon macOS (aarch64-darwin)
- **User**: piwonka
- **Purpose**: Work macOS setup
- **Modules**:
  - `./modules/darwin` - System-level macOS configuration
  - `./modules/home-manager` - Base home-manager configuration
  - `./modules/home-manager/mac-work` - Work-specific macOS home configuration

### Home Manager Configurations (Linux)

#### `homeConfigurations.raspberrypi`
- **Platform**: ARM64 Linux (aarch64-linux)
- **User**: piwonka
- **Purpose**: Raspberry Pi setup
- **Modules**:
  - `./modules/home-manager` - Base home-manager configuration
  - `./modules/home-manager/linux-home` - Personal Linux home configuration

#### `homeConfigurations.ec2`
- **Platform**: x86_64 Linux
- **User**: ec2-user
- **Purpose**: AWS EC2 instance setup
- **Modules**:
  - `./modules/home-manager` - Base home-manager configuration
  - `./modules/home-manager/linux-home` - Personal Linux home configuration

#### `homeConfigurations.clouddesktop`
- **Platform**: x86_64 Linux
- **User**: piwonka
- **Purpose**: Cloud desktop environment
- **Modules**:
  - `./modules/home-manager` - Base home-manager configuration
  - `./modules/home-manager/linux-work` - Work-specific Linux configuration

#### `homeConfigurations.clouddesktop-arm`
- **Platform**: ARM64 Linux (aarch64-linux)
- **User**: piwonka
- **Purpose**: ARM-based cloud desktop environment
- **Modules**:
  - `./modules/home-manager` - Base home-manager configuration
  - `./modules/home-manager/linux-work` - Work-specific Linux configuration

## Usage

### macOS (Darwin)

Build and activate a Darwin configuration:
```bash
# Personal Mac
nix build .#darwinConfigurations.mac.system
sudo ./result/sw/bin/darwin-rebuild switch --flake .#mac

# Work Mac
nix build .#darwinConfigurations.mac-work.system
sudo ./result/sw/bin/darwin-rebuild switch --flake .#mac-work
```

#### Herdr Desktop

Both Mac configurations install Herdr Desktop (the `herdr-app` Homebrew cask)
alongside the `herdr` CLI and provide `uv` through Home Manager.
Each activation restores writable copies of [the desktop settings, keybindings,
themes, and main-copy layout](modules/home-manager/files/herdr-app) in `~/.config/herdr-app`.
Herdr follows macOS appearance with copies of Ghostty's TokyoNight Moon (dark)
and Catppuccin Latte (light) palettes and the same red selection background.
To keep UI changes, save them **before the next switch** and review the diff.

```bash
./save-herdr-config.sh --desktop
git diff -- modules/home-manager/files/herdr-app
```

Without `--desktop`, the script still saves the CLI's `config.toml`.
Sessions, window state, bundled layouts and mods stay local. Install the
Gitview mod separately to use its panel in `main-copy` and its Cmd-G and
Cmd-Shift-G shortcuts.

##### Detailed lazygit graphs

Both Mac configurations install 1Password and its CLI. On a new Mac, run the
Darwin switch above, sign in to 1Password, and enable **Settings → Developer →
Integrate with 1Password CLI**. Switch again and approve the request if prompted.

When an original is missing or empty, Home Manager uses [berkeley-mono.py](./berkeley-mono.py)
to retrieve the **Berkeley Mono OTF** Document once per activation. It reads the
ZIP in memory and restores only missing or empty files into `~/Library/Fonts`.
If the CLI or document is unavailable, activation continues and retries on
the next switch. With all four files present, activation skips 1Password.

To create the Document **once** from a Mac with the licensed originals, run
`python3 berkeley-mono.py --save` as your normal user. This creates a new
Document in your account's default personal vault. Avoid duplicate titles.
The four files in `~/Library/Fonts` are
`BerkeleyMono-Regular.otf`, `BerkeleyMono-Bold.otf`, `BerkeleyMono-Oblique.otf`,
and `BerkeleyMono-Bold-Oblique.otf`.

Home Manager runs [patch-herdr-font.py](./patch-herdr-font.py) when any of
the four patched styles is missing or empty and all originals are available.
Once installed, subsequent switches skip the font patch.
To rebuild after updating Berkeley Mono, run this from the repo as your normal user.

```bash
./patch-herdr-font.py
```

If the originals are elsewhere, run `./patch-herdr-font.py "/path/to/OTF"`.
The script downloads and verifies [Flog Symbols](https://github.com/rbong/flog-symbols),
adds lazygit's 62 graph symbols to copies of all four styles, and installs
**Berkeley Mono Graph** in `~/.config/herdr-app/fonts/`. It selects that family
in Herdr Desktop's `settings.json`. The original fonts and Ghostty stay unchanged.

Open Herdr Desktop and run `lg log` to check for connected circles in the
commit graph. Restart Herdr if it was already open and still shows question marks.
Keep the licensed fonts and generated copies out of Git.

### Linux (Home Manager)

Build and activate a home-manager configuration:
```bash
# Raspberry Pi
nix build .#homeConfigurations.raspberrypi.activationPackage
./result/activate

# EC2 instance
nix build .#homeConfigurations.ec2.activationPackage
./result/activate

# Cloud desktop (x86_64)
nix build .#homeConfigurations.clouddesktop.activationPackage
./result/activate

# Cloud desktop (ARM64)
nix build .#homeConfigurations.clouddesktop-arm.activationPackage
./result/activate
```

### Linux cloud desktop stack limit

If `nixs` reports `Stack size hard limit is 10485760`, the cloud desktop's
systemd configuration caps the stack at 10 MiB. Nix requests 60 MiB, and an
unprivileged shell cannot raise that inherited hard limit.

Run this once from the flake directory on each affected Linux host:

```bash
nix run .#fix-nix-stack-limit
```

The command uses `sudo` to install
`/etc/systemd/system.conf.d/90-nix-stack-limit.conf` and reload systemd. It keeps
the 10 MiB soft limit and raises the hard limit to 64 MiB, overriding the host's
`50-limits.conf`. This host setup is separate from Home Manager activation
because standalone Home Manager manages user configuration.

Existing services and sessions keep their inherited limits. Reboot when
convenient so SSH, Eternal Terminal, the user service manager, and the Nix daemon
all inherit the new limit. After reconnecting, `ulimit -Hs` should report
`65536`, and `nixs` should no longer produce the warning. The first setup command
may still print the warning because Nix starts before the fix is installed.

To use the higher limit immediately in the current Fish session:

```fish
sudo prlimit --pid $fish_pid --stack=:67108864
```

This raises only that shell's hard limit; it does not update other existing
sessions or services.

## Module Structure

- `modules/darwin/` - macOS system-level configurations (fonts, system settings, etc.)
- `modules/home-manager/` - Base home-manager configuration shared across all systems
- `modules/home-manager/mac-home/` - Personal macOS-specific home configuration
- `modules/home-manager/mac-work/` - Work macOS-specific home configuration
- `modules/home-manager/linux-home/` - Personal Linux-specific home configuration
- `modules/home-manager/linux-work/` - Work Linux-specific home configuration

## Dependencies

This flake uses the following inputs:
- **nixpkgs**: Main package repository (nixpkgs-unstable)
- **home-manager**: Manages user environment and dotfiles
- **darwin**: Provides macOS system-level configuration capabilities

## Security

This repository uses git-crypt for encrypting sensitive configuration files. Encrypted files are marked in `.gitattributes`.
