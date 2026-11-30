# Display power for the LXQt/X11 hosts.
#
# Two LXQt autostart programs fight over the X server's saver and DPMS:
#   - XScreenSaver takes over the saver and leaves DPMS disabled, so the
#     screen animates but the panel never powers off.
#   - lxqt-powermanagement rewrites the DPMS timeouts to 0 0 0 at startup so
#     that it can power the panel off on its own 10/5-minute schedule.
# Both autostart entries are shadowed with Hidden=true; the X server gets the
# timeouts directly instead.
#
# The machines are k3s nodes: they must not suspend on idle or on lid close.

{ config, pkgs, lib, ... }:

with lib;

let
  cfg = config.my_services.displayPower;
  xset = "${pkgs.xset}/bin/xset";
in
{
  options.my_services.displayPower = {
    enable = mkEnableOption "screen blanking/DPMS and no idle suspend on LXQt hosts";

    idleSeconds = mkOption {
      type = types.ints.positive;
      default = 60;
      description = "Seconds of inactivity before the screen blanks and the panel powers off.";
    };

    neverSuspend = mkOption {
      type = types.bool;
      default = true;
      description = "Ignore idle and lid-close events so the host keeps running 24x7.";
    };
  };

  config = mkIf cfg.enable {
    home-manager.users.fahimalizain.xdg.configFile = {
      # Same filename as lxqt-session's system entry, so this one wins.
      "autostart/lxqt-xscreensaver-autostart.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=XScreenSaver
        Exec=xscreensaver -no-splash
        Hidden=true
      '';

      "autostart/lxqt-powermanagement.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=Power Management
        Exec=lxqt-powermanagement
        Hidden=true
      '';

      # Standby/suspend stages stay off (0); the panel powers off at the timeout.
      "autostart/display-power.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=Display power
        Exec=${xset} s ${toString cfg.idleSeconds} 0 dpms 0 0 ${toString cfg.idleSeconds}
        NoDisplay=true
      '';
    };

    services.logind.settings.Login = mkIf cfg.neverSuspend {
      IdleAction = "ignore";
      HandleLidSwitch = "ignore";
      HandleLidSwitchExternalPower = "ignore";
      HandleLidSwitchDocked = "ignore";
    };
  };
}
