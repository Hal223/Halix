{...}: {
  imports = [
    ./hardware-configuration.nix
    ../../profiles/desktop.nix
  ];

  networking.hostName = "halix";

  # Features on top of the desktop profile
  hal = {
    hyprland.enable = true;
    docker.enable = true;
    steam.enable = true;
    # Local AI: Ollama (ROCm) + Hermes Agent
    ollama.enable = true;
    # Tiling session with the Noctalia shell; pick "Sway" in ly.
    sway.enable = true;

    # Monitors left to right, shared by sway and the Noctalia bar.
    # Change `scale` to adjust UI size per screen (1.0 = native, 1.5 / 2.0 =
    # bigger). Names: swaymsg -t get_outputs
    outputs = [
      {
        name = "DP-1";
        width = 2560;
        height = 1440;
        refresh = 239.97;
      }
    ];
  };

  # Dotfiles: stow these packages from ~/Dotfiles-halix into ~/
  hal.dotfiles.stowPackages = [
    "hypr"
    "ags"
  ];

  system.stateVersion = "26.05";
}
