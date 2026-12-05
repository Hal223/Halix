{
  config,
  pkgs,
  lib,
  ...
}: {
  options.hal.claudeDesktop.enable = lib.mkEnableOption "the Claude desktop app";

  config = lib.mkIf config.hal.claudeDesktop.enable {
    # Sign-in is kept in the Secret Service keyring (gnome-keyring, enabled
    # by hal.security).
    environment.systemPackages = [(pkgs.callPackage ./package.nix {})];
  };
}
