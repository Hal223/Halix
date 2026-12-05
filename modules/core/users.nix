{
  config,
  lib,
  ...
}: let
  cfg = config.hal.user;
in {
  options.hal.user = {
    enable = lib.mkEnableOption "the primary user account" // {default = true;};

    name = lib.mkOption {
      type = lib.types.str;
      default = "hal";
      description = "Login name of the primary user.";
    };

    description = lib.mkOption {
      type = lib.types.str;
      default = "Hal";
      description = "Full name (GECOS) of the primary user.";
    };

    uid = lib.mkOption {
      type = lib.types.int;
      default = 1000;
      description = ''
        UID of the primary user, used for paths like /run/user/<uid>.
        Not pinned on the account; must match the UID NixOS assigned.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # Define a user account. Don't forget to set a password with ‘passwd’.
    users.users.${cfg.name} = {
      isNormalUser = true;
      description = cfg.description;
      extraGroups = [
        "networkmanager"
        "wheel"
        "video"
        "audio"
      ];
    };
  };
}
