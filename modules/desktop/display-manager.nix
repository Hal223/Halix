{
  config,
  pkgs,
  lib,
  ...
}: {
  options.hal.displayManager.enable = lib.mkEnableOption "ly display manager with COSMIC and Cinnamon sessions";

  config = lib.mkIf config.hal.displayManager.enable {
    services.displayManager.ly.enable = true;

    #services.displayManager.cosmic-greeter.enable = true;
    services.desktopManager.cosmic.enable = true;
    services.xserver.desktopManager.cinnamon.enable = true;

    security.pam.services.ly.enableGnomeKeyring = true;

    # Password only at login (ly substacks `login`; TTY logins use it too).
    # A fingerprint login gives pam_gnome_keyring no password, so the login
    # keyring stays locked and prompts after login. The fingerprint still
    # works for sudo and swaylock.
    security.pam.services.login.fprintAuth = false;
    security.pam.services.ly.fprintAuth = false;

    environment.systemPackages = with pkgs; [
      grim # screenshot functionality
      slurp # screenshot functionality
      wl-clipboard # wl-copy and wl-paste for copy/paste from stdin / stdout
      mako # notification system
      gnome-keyring # Or use 'pass' or 'kwallet' depending on your desktop
      xdg-utils # Essential for opening external URLs/links
    ];
  };
}
