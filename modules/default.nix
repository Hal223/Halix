# Every module is imported unconditionally; each one is gated by its own
# `hal.<name>.enable` option.  Import order matters for list-typed options
# (systemPackages, extraPortals, extraGroups), so keep it stable.
{...}: {
  imports = [
    ./core

    # Desktop & Wayland
    ./desktop/wayland.nix
    ./desktop/fonts.nix
    ./desktop/display-manager.nix
    ./desktop/hyprland/hyprland.nix
    ./desktop/sway/sway.nix
    ./desktop/outputs.nix
    ./desktop/noctalia.nix

    # Hardware
    ./hardware/nvidia-prime.nix

    # Services
    ./services/docker.nix
    ./services/syncthing.nix
    ./services/ollama.nix
    ./services/mullvad-vpn.nix

    # Programs
    ./programs/common.nix
    ./programs/firefox.nix
    ./programs/media.nix
    ./programs/development.nix
    ./programs/yazi.nix
    ./programs/steam.nix
    ./programs/terminal.nix
    ./programs/halix-cli.nix
    ./programs/claude-desktop
    ./programs/hermes-desktop.nix
  ];
}
