{
  config,
  lib,
  ...
}: {
  options.hal.mullvadVpn.enable = lib.mkEnableOption "Mullvad VPN with GUI";

  config = lib.mkIf config.hal.mullvadVpn.enable {
    # VPN solution moving away from PIA as hassle to config in nix 2026-01-17
    services.mullvad-vpn.enable = true;
    services.mullvad-vpn.gui.enable = true;
  };
}
