{
  config,
  pkgs,
  lib,
  ...
}: let
  outputLines =
    map (o: "output ${o.name} mode ${toString o.width}x${toString o.height}${lib.optionalString (o.refresh != null) "@${toString o.refresh}Hz"} scale ${toString o.scale} pos ${toString o.x} 0")
    config.hal.outputsPlaced;

  swayConfig = pkgs.writeText "sway-config" (import ./config.nix {
    inherit pkgs;
    outputs = lib.concatStringsSep "\n" outputLines;
  });
in {
  options.hal.sway.enable = lib.mkEnableOption "Sway compositor with Noctalia shell";

  # ---------------------------------------------------------------------------
  # Sway – the config from ./config.nix is baked into the sway wrapper
  # (sway --config <store path>), so ~/.config/sway/config is never read.
  # Monitors come from hal.outputs; the bar from ../noctalia.nix.
  # ---------------------------------------------------------------------------
  config = lib.mkIf config.hal.sway.enable {
    programs.sway = {
      enable = true;
      wrapperFeatures.gtk = true;
      extraPackages = with pkgs; [
        swaylock
        swayidle
        brightnessctl
      ];
      # Session-only env: let gsettings pick the (Noctalia-recolored) GTK
      # theme instead of the global GTK_THEME, and send Qt apps to qt6ct.
      extraSessionCommands = ''
        unset GTK_THEME
        export QT_QPA_PLATFORMTHEME=qt6ct
      '';
      extraOptions =
        ["--config" "${swayConfig}"]
        # Sway refuses to start with the NVIDIA driver loaded unless told to.
        ++ lib.optional config.hal.nvidiaPrime.enable "--unsupported-gpu";
    };
  };
}
