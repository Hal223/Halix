{
  pkgs,
  inputs,
  ...
}: {
  imports = [
    ./hardware-configuration.nix

    # Hardware optimizations for Dell Precision (Tiger Lake-H / NVMe SSD)
    inputs.nixos-hardware.nixosModules.common-cpu-intel
    inputs.nixos-hardware.nixosModules.common-pc-laptop-ssd

    ../../profiles/laptop.nix
  ];

  # Set the hostName for the new computer
  networking.hostName = "halix-laptop";

  # Features on top of the laptop profile
  hal = {
    ollama.enable = false;
    steam.enable = true;
    # Tiling session with the Noctalia shell; pick "Sway" in ly.
    sway.enable = true;

    # Monitors left to right, shared by sway and the Noctalia bar.
    # Change `scale` to adjust UI size per screen (1.0 = native, 1.5 / 2.0 =
    # bigger). Names: swaymsg -t get_outputs
    outputs = [
      {
        name = "eDP-1"; # laptop panel
        width = 3840;
        height = 2160;
        scale = 2.0;
        barScale = 1.5; # Noctalia bar size on this screen
      }
      {
        name = "DP-7"; # LG UltraGear
        width = 3840;
        height = 2160;
        scale = 2.0;
        barScale = 1.5;
      }
    ];

    # NVIDIA RTX A3000 Mobile + Intel PRIME Offload
    nvidiaPrime = {
      enable = true;
      intelBusId = "PCI:0:2:0";
      nvidiaBusId = "PCI:1:0:0";
    };
  };

  # Dotfiles: add stow packages here as this host grows a dotfiles profile
  # ("hypr" and "ags" need hal.hyprland.enable = true)
  hal.dotfiles.stowPackages = [];

  # Change this to the version of NixOS installed on the new machine
  system.stateVersion = "26.05";

  # Intel Hardware Acceleration (VA-API / QuickSync)
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      intel-media-driver
      vpl-gpu-rt
    ];
  };
}
