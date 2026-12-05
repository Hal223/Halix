{...}: {
  imports = [
    # Include the results of the hardware scan (generate on the target machine using: nixos-generate-config)
    ./hardware-configuration.nix

    # Pick a profile: desktop.nix, or laptop.nix (desktop + power management)
    ../../profiles/desktop.nix
  ];

  # Set the hostName for the new computer
  networking.hostName = "halix-template";

  # Features on top of the profile (see modules/ for all hal.*.enable options)
  hal = {
    docker.enable = true;
  };

  # Dotfiles: set stow packages appropriate for this host when deploying
  hal.dotfiles.stowPackages = [];

  # Change this to the version of NixOS installed on the new machine
  system.stateVersion = "26.05";
}
