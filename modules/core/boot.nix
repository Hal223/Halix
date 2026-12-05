{
  config,
  lib,
  ...
}: {
  options.hal.boot.enable = lib.mkEnableOption "systemd-boot bootloader" // {default = true;};

  config = lib.mkIf config.hal.boot.enable {
    # Bootloader.
    boot.loader.systemd-boot.enable = true;
    boot.loader.efi.canTouchEfiVariables = true;
  };
}
