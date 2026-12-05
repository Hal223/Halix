{
  config,
  lib,
  ...
}: {
  options.hal.baseServices.enable = lib.mkEnableOption "base system services (fwupd, printing, libinput, lid handling)" // {default = true;};

  config = lib.mkIf config.hal.baseServices.enable {
    services.fwupd.enable = true;
    # fwupdmgr refresh needs polkit. Its timer is Persistent, so it can fire mid
    # `nixos-rebuild switch` while polkit is restarting (after a rules change),
    # fail with "PolicyKit daemon is not available", and fail the whole switch.
    systemd.services.fwupd-refresh.after = ["polkit.service"];

    # stay on on lid close
    services.logind.settings.Login.HandleLidSwitchExternalPower = "ignore";

    # Enable CUPS to print documents.
    services.printing.enable = true;

    services.libinput.enable = true;
  };
}
