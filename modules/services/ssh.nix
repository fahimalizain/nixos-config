# OpenSSH server for the NixOS hosts.
#
# Key-only: no login password is defined in this repo, so password and
# keyboard-interactive authentication are disabled. Each host passes the
# public key(s) already managed for its SSH client in hosts/<host>/home.nix;
# private halves stay in 1Password.

{ config, lib, ... }:

with lib;

let
  cfg = config.my_services.ssh;
in
{
  options.my_services.ssh = {
    enable = mkEnableOption "OpenSSH server";

    user = mkOption {
      type = types.str;
      default = "fahimalizain";
      description = "User whose authorized_keys is populated.";
    };

    authorizedKeys = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Public keys allowed to log in as the configured user.";
    };
  };

  config = mkIf cfg.enable {
    # services.openssh opens port 22 in the firewall by default.
    services.openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
      };
    };

    users.users.${cfg.user}.openssh.authorizedKeys.keys = cfg.authorizedKeys;
  };
}
