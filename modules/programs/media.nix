{
  config,
  pkgs,
  lib,
  ...
}: {
  options.hal.media.enable = lib.mkEnableOption "media and chat applications";

  config = lib.mkIf config.hal.media.enable {
    environment.systemPackages = with pkgs; [
      discord
      stoat-desktop
      webcord
      r2modman
      webcord
      spotify
      audacity
      vlc
      feh
    ];
  };
}
