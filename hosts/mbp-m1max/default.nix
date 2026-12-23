{ config, pkgs, inputs, lib, ... }:

{
  imports = [
    ../../modules/services/cloudflare.nix
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";

  nix.package = pkgs.lix;

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    always-allow-substitutes = true;
    trusted-substituters = [ "https://cache.lix.systems" ];
    trusted-public-keys = [ "cache.lix.systems:aBnZUw8zA7H35Cz2RyKFVs3H4PlGTLawyY5KRbvJR8o=" ];
    extra-nix-path = [ "nixpkgs=flake:nixpkgs" ];
  };

  users.users.fahimalizain.home = "/Users/fahimalizain";

  system.primaryUser = "fahimalizain";

  homebrew = {
    enable = true;
    taps = [
      "anomalyco/tap"
      "esengine/reasonix"
      "agentwrapper/tap"
      "hashicorp/tap"
      "mobile-dev-inc/tap"
      "stablyai/orca"
    ];
    brews = [
      "agent-browser"
      "awscli"
      "bazelisk"
      "buildifier"
      "cloudflare-wrangler"
      "ffmpeg"
      "gh"
      "hashicorp/tap/terraform"
      "herdr"         # terminal workspace manager for AI coding agents (bottled)
      "mobile-dev-inc/tap/maestro"
      "node"          # system Node/npm (openchamber CLI + general use)
      "nvm"           # per-project Node versions; not used for openchamber
      "rclone"
      "render"        # Render CLI (official Go binary; in homebrew-core, no tap)
      "ripgrep"
      "scrcpy"
      "yt-dlp"
      { name = "openjdk@21"; link = true; }
    ];
    casks = [
      # Migrated out of homebrew-core to homebrew-cask on 2026-10-06
      # (Homebrew/homebrew-core@6ba16894, "azure-cli: migrate to
      # homebrew-cask"), so it must be a cask; `brew "azure-cli"` no longer
      # resolves and fails the whole brew bundle.
      "azure-cli"
      "esengine/reasonix/reasonix"
      "tailscale-app"
      "lulu"
      "jordanbaird-ice@beta"
      "rustdesk"
      "1password"
      "1password-cli"
      "claude-code@latest"  # latest channel: stable lags ~a week and is still pre-Opus 5.6
      "google-chrome"
      "anomalyco/tap/hex"  # local voice dictation (Hex.app)
      "microsoft-teams"
      "iina"
      "obs"
      "visual-studio-code"
      "slack"
      "discord"
      "whatsapp"
      "spotify"
      "sony-ps-remote-play"
      "obsidian"
      "conductor"
      "docker-desktop"
      "shottr"
      "stats"
      "keepingyouawake"
      "ghostty"
      "openscad@snapshot"
      "utm"
      "antigravity"
      "kicad"
      "linearmouse"
      "openchamber"          # macOS desktop GUI app (different from the @openchamber/web CLI in home.nix)
      "cursor"
      "crossover"
      "android-studio"
      # adb/fastboot/hprof-conv come from the Android SDK's platform-tools,
      # which home.nix puts on PATH.  Installing this cask would add a second
      # copy that shadows the SDK in /opt/homebrew/bin.
      "anomaly-spaceman"     # tiling window manager; self-updates (replaces aerospace)
      "raycast"
      "superwhisper"
      "wezterm"
      "agentwrapper/tap/agent-orchestrator"  # desktop supervisor for parallel coding agents
      "block-buzz"
      "session-manager-plugin"  # AWS SSM Session Manager plugin (for `aws ssm start-session`)
      "blender"                 # 3D creation suite; also exposes `blender` CLI for headless renders
      "stablyai/orca/orca"      # Orca, from the stablyai/orca tap
    ];
    onActivation = {
      autoUpdate = true;
      # `zap` makes nix-darwin run `brew bundle ... --zap --force-cleanup` in a
      # single pass (nix-darwin >= 26.05).  If that exits non-zero, activation
      # aborts *before* home-manager runs.  When `nrs` ends without the
      # expected "Activating home-manager configuration" line, re-run it or
      # temporarily switch to `cleanup = "uninstall"`.
      cleanup = "zap";
      # The esengine/reasonix cask is incompatible with Homebrew 7's install
      # steps DSL ("undefined ... staged_path"), which fails the whole bundle.
      # Skip it until the tap regenerates the cask; it stays installed and
      # cleanup still counts it as a kept cask.
      extraEnv.HOMEBREW_BUNDLE_CASK_SKIP = "reasonix esengine/reasonix/reasonix";
    };
  };

  nixpkgs.config.allowUnfree = true;

  nixpkgs.overlays = [
    (final: prev: {
      # direnv shell integration tests crash on macOS with Killed: 9 (SIGKILL).
      # Tracked upstream: https://github.com/NixOS/nixpkgs/issues/507531
      # Caused by libarchive 3.8.4 -> 3.8.6 update breaking fish/zsh tests.
      # Only run Go unit tests; skip all shell-specific tests.
      direnv = prev.direnv.overrideAttrs (old: {
        checkPhase = ''
          runHook preCheck
          make -j$NIX_BUILD_CORES test-go
          runHook postCheck
        '';
      });
    })
  ];

  environment.systemPackages = with pkgs; [
    python312
    poetry
    uv
    tmux
  ];


  system.defaults.dock = {
    # Top-left hot corner -> Mission Control
    wvous-tl-corner = 2;
    # Top-right hot corner -> Mission Control
    wvous-tr-corner = 2;
  };

  # Third-party taps (esengine/reasonix) need explicit
  # trust before `brew bundle` runs, otherwise `command-not-found` and
  # other brew commands will prompt.  Without `--force-cleanup`, `zap`
  # preserves tap state across rebuilds, so a single `mkBefore` trust is
  # enough.
  system.activationScripts.homebrew.text = lib.mkBefore ''
    ${lib.concatMapStrings (tap: ''
      echo "trusting ${tap.name} tap..." >&2
      sudo -u ${lib.escapeShellArg config.homebrew.user} --set-home /opt/homebrew/bin/brew trust ${tap.name} 2>/dev/null || true
    '') config.homebrew.taps}
  '';

  system.stateVersion = 5;

  # This only adds Zero Trust hosts entries to /etc/hosts.
  my_services.cloudflare = {
    zerotrust.fahimalizain.enable = true;
    tunnel.enable = true;  # Installs cloudflared for ngrok-like tunnels
  };
}
