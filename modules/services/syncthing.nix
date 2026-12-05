{
  config,
  lib,
  ...
}: let
  user = config.hal.user.name;
in {
  options.hal.syncthing.enable = lib.mkEnableOption "Syncthing for the primary user";

  config = lib.mkIf config.hal.syncthing.enable {
    services.syncthing = {
      enable = true;
      user = user;
      dataDir = "/home/${user}/Sync";
      configDir = "/home/${user}/.config/syncthing";
    };
  };
}
