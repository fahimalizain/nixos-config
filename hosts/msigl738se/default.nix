# MSI GL73 8SE (msigl738se)
#
# k3s agent (worker) joining the thinkpad-nixos control plane over Tailscale.
# Mirrors hosts/thinkpad-nixos except:
#   - hostname is msigl738se
#   - k3s runs as an agent, not a server
#   - no battery charge threshold (the ThinkPad module uses a Lenovo EC
#     interface this machine does not have)
#
# Keep this file in sync with the live system: anything configured by hand
# outside this repo will be lost on the next rebuild.

{ config, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./autostart.nix
    ../../modules/programs/1password.nix
    ../../modules/programs/rustdesk.nix
    ../../modules/services/display-power.nix
    ../../modules/services/k3s.nix
    ../../modules/services/tailscale.nix
  ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Networking
  networking.hostName = "msigl738se";
  networking.networkmanager.enable = true;

  # NetworkManager applet for the LXQt panel
  programs.nm-applet.enable = true;

  # SSH server. Key-only: the account has no password set, so password and
  # keyboard-interactive logins are disabled. services.openssh opens port 22
  # in the firewall automatically.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  # Public keys allowed to log in as fahimalizain. The private halves stay in
  # 1Password; the matching public key is managed in hosts/msigl738se/home.nix
  # for the client side. Add further keys here as needed.
  users.users.fahimalizain.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKCnOaNsNW56S75t1Ykee15eXOruLxxKqvksGE1t5afA MSIGL738SE-NixOS"
  ];

  # Time zone
  time.timeZone = "Asia/Kolkata";

  # Locale
  i18n.defaultLocale = "en_IN";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_IN";
    LC_IDENTIFICATION = "en_IN";
    LC_MEASUREMENT = "en_IN";
    LC_MONETARY = "en_IN";
    LC_NAME = "en_IN";
    LC_NUMERIC = "en_IN";
    LC_PAPER = "en_IN";
    LC_TELEPHONE = "en_IN";
    LC_TIME = "en_IN";
  };

  # User account
  users.users.fahimalizain = {
    isNormalUser = true;
    description = "Fahim Ali Zain";
    extraGroups = [ "networkmanager" "wheel" ];
  };

  # Extra data disks. Both already contain ext4 filesystems; they are mounted
  # by UUID so renaming a label or adding another disk cannot change what is
  # mounted where.
  #
  # nofail keeps the machine bootable (and reachable over Tailscale for
  # recovery) if a data disk dies or is unplugged, at the cost of k3s falling
  # back to the root filesystem for any hostPath volume on the missing disk.
  fileSystems."/mnt/data" = {
    device = "/dev/disk/by-uuid/ccfd74f0-d926-4653-afa9-8ff5b7a99f5d";
    fsType = "ext4";
    options = [ "nofail" "x-systemd.device-timeout=10s" ];
  };

  fileSystems."/mnt/storage-fast" = {
    device = "/dev/disk/by-uuid/31269da6-02aa-4596-bc90-8cc03f8284b3";
    fsType = "ext4";
    options = [ "nofail" "x-systemd.device-timeout=10s" ];
  };

  # Parent directory for k3s hostPath volumes. Kept root-owned: kubelet and
  # the k3s local-path provisioner run as root, and per-workload ownership is
  # set by the manifests in the homek3s repo (initContainer/securityContext),
  # not here.
  systemd.tmpfiles.rules = [
    "d /mnt/data/k3s 0755 root root -"
    "d /mnt/storage-fast/k3s 0755 root root -"
    # qBittorrent downloads. Owned by its service user so the daemon can
    # create torrent subdirectories there; world-readable for Jellyfin/other
    # consumers on the cluster.
    "d /mnt/data/downloads 0755 qbittorrent qbittorrent -"
  ];

  # Refuse to start k3s unless both data disks are mounted. Without this,
  # nofail would let k3s come up and silently write hostPath volumes to the
  # root filesystem when a disk is missing.
  systemd.services.k3s.unitConfig.RequiresMountsFor = [
    "/mnt/data"
    "/mnt/storage-fast"
  ];

  # X11 + LXQt desktop
  services.xserver.enable = true;
  services.xserver.displayManager.lightdm.enable = true;
  services.xserver.desktopManager.lxqt.enable = true;
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Printing
  services.printing.enable = true;

  # Audio with PipeWire
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # Firefox
  programs.firefox.enable = true;

  # qBittorrent, headless with the Web UI. Runs as the dedicated
  # `qbittorrent` system user; its profile lives on the root disk, downloads
  # go to the 1TB data disk (see the tmpfiles rule above).
  #
  # Settings are deliberately not pinned via serverConfig: that option makes
  # the module rewrite qBittorrent.conf on every service start, which would
  # undo anything changed in the Web UI (including the password). Set the
  # default save path to /mnt/data/downloads once in the Web UI instead.
  #
  # The Web UI is reachable over the tailnet only. On first start qBittorrent
  # prints a temporary admin password to the journal:
  #   journalctl -u qbittorrent | grep 'temporary password'
  services.qbittorrent = {
    enable = true;
    webuiPort = 8080;
    # Record acceptance of the legal notice instead of printing it at every
    # start. Without this, qbittorrent-nox still starts, it is just noisy.
    extraArgs = [ "--confirm-legal-notice" ];
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 8080 ];

  # nofail would otherwise let qBittorrent start with /mnt/data missing and
  # write downloads into an empty directory on the root filesystem.
  systemd.services.qbittorrent.unitConfig.RequiresMountsFor = [ "/mnt/data" ];

  # 1Password GUI + CLI. polkitPolicyOwners lets the GUI unlock without a
  # root authentication prompt.
  my_programs._1password = {
    enable = true;
    username = "fahimalizain";
  };

  # Start 1Password minimised to the system tray on login.
  # autostart.nix writes ~/.config/autostart/1password.desktop.
  my_services.autostart._1password = true;

  # RustDesk remote desktop. The module installs rustdesk-flutter and runs
  # the background service, so incoming connections work without a login.
  my_programs.rustdesk.enable = true;

  # Start the RustDesk GUI on login.
  # autostart.nix writes ~/.config/autostart/rustdesk.desktop.
  my_services.autostart.rustdesk = true;

  # Screen blanks and the panel powers off after a minute idle; the machine
  # itself never suspends, including on lid close (k3s worker).
  my_services.displayPower.enable = true;

  # k3s worker joining the control plane on thinkpad-nixos. The join token
  # is a secret and is deliberately not in this public repo. Before the
  # first start, copy it from the server:
  #
  #   sudo install -d -m 700 /var/lib/rancher/k3s
  #   ssh -t fahimalizain@thinkpad-nixos.tail8395b3.ts.net \
  #     'sudo cat /var/lib/rancher/k3s/server/node-token' \
  #     | tr -d '\r' \
  #     | sudo install -m 600 /dev/stdin /var/lib/rancher/k3s/agent-token
  #
  # k3s restarts until the file exists. Tailscale must also be logged in
  # (`sudo tailscale up`) before the agent can reach the server.
  my_services.k3s = {
    enable = true;
    role = "agent";
    serverAddr = "https://thinkpad-nixos.tail8395b3.ts.net:6443";
    tokenFile = "/var/lib/rancher/k3s/agent-token";

    # Pin kubelet/flannel to the tailnet. The firewall only allows 10250/tcp
    # and 8472/udp on tailscale0; advertising the Wi-Fi address would bypass
    # Tailscale and get dropped.
    nodeIP = "100.95.21.21";
    flannelInterface = "tailscale0";

    # kubelet rejects node-role.kubernetes.io/* through --node-label. Apply
    # the worker role once after the node joins:
    #   sudo k3s kubectl label node msigl738se node-role.kubernetes.io/worker=
  };

  # Stable address for the agent, independent of Wi-Fi/DHCP changes. The
  # k3s module opens kubelet and flannel ports on tailscale0 when this is
  # enabled.
  my_services.tailscale.enable = true;

  # Allow unfree packages (1Password is unfree)
  nixpkgs.config.allowUnfree = true;

  # System packages
  environment.systemPackages = with pkgs; [
    vim
    wget
    vscode
    google-chrome
    nodejs
    btop
    jq           # JSON processor for shell pipelines
    # Not in the stock install, but the nrs/nrb aliases run a pre-build hook
    # that calls git, and flakes only see git-tracked files.
    git
  ];

  # nix-ld lets unpatched binaries run (VS Code extensions, pip wheels, ...)
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc
    zlib
    openssl
  ];

  # Required to rebuild this system from the flake in ~/nixos-config.
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # First NixOS release installed on this machine — do not bump.
  system.stateVersion = "26.05";
}
