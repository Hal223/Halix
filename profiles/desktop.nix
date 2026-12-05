# Graphical workstation baseline shared by every host.
# Uses mkDefault so a host can still set any of these to false.
{lib, ...}: {
  hal = {
    # Desktop & Wayland
    wayland.enable = lib.mkDefault true;
    fonts.enable = lib.mkDefault true;
    displayManager.enable = lib.mkDefault true;

    # Services
    syncthing.enable = lib.mkDefault true;
    mullvadVpn.enable = lib.mkDefault true;

    # Programs
    common.enable = lib.mkDefault true;
    firefox.enable = lib.mkDefault true;
    media.enable = lib.mkDefault true;
    development.enable = lib.mkDefault true;
    yazi.enable = lib.mkDefault true;
    terminal.enable = lib.mkDefault true;
    halixCli.enable = lib.mkDefault true;
    claudeDesktop.enable = lib.mkDefault true;
    hermesDesktop.enable = lib.mkDefault true;
  };
}
