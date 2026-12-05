{
  config,
  lib,
  ...
}: {
  options.hal.networking.enable = lib.mkEnableOption "NetworkManager" // {default = true;};

  config = lib.mkIf config.hal.networking.enable {
    # Enable networking
    networking.networkmanager.enable = true;
  };
}
