{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.hal.boot;
in {
  options.hal.boot = {
    enable = lib.mkEnableOption "systemd-boot bootloader" // {default = true;};

    # Lanzaboote replaces the stock systemd-boot installer and signs the boot
    # chain with keys in /var/lib/sbctl. Create them first: `sudo sbctl create-keys`.
    secureBoot = lib.mkEnableOption "UEFI Secure Boot via lanzaboote";
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      boot.loader.systemd-boot.enable = !cfg.secureBoot;
      boot.loader.efi.canTouchEfiVariables = true;
    }

    (lib.mkIf cfg.secureBoot {
      boot.lanzaboote = {
        enable = true;
        pkiBundle = "/var/lib/sbctl";
      };
      environment.systemPackages = [pkgs.sbctl];
    })
  ]);
}
