# Laptop = desktop baseline + firmware and power management.
{...}: {
  imports = [./desktop.nix];

  # Firmware and microcode
  hardware.enableRedistributableFirmware = true;

  # Power management & thermals
  services.power-profiles-daemon.enable = true;
  services.thermald.enable = true;
}
