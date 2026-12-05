# Monitor layout shared by sway and the Noctalia bar.
{
  config,
  lib,
  ...
}: let
  outputType = lib.types.submodule {
    options = {
      name = lib.mkOption {
        type = lib.types.str;
        description = "Output name (e.g. eDP-1, DP-7). List with: swaymsg -t get_outputs";
      };
      width = lib.mkOption {type = lib.types.ints.positive;};
      height = lib.mkOption {type = lib.types.ints.positive;};
      refresh = lib.mkOption {
        type = lib.types.nullOr lib.types.number;
        default = null;
        description = "Refresh rate in Hz; null lets the compositor pick.";
      };
      scale = lib.mkOption {
        type = lib.types.number;
        default = 1.0;
        description = "UI scale factor (1.0, 1.25, 1.5, 2.0, ...).";
      };
      barScale = lib.mkOption {
        type = lib.types.nullOr lib.types.number;
        default = null;
        description = "Noctalia bar content scale on this monitor (on top of `scale`); null = Noctalia default.";
      };
    };
  };
in {
  options.hal.outputs = lib.mkOption {
    description = "Monitors, left to right. Positions are computed from width / scale.";
    default = [];
    example = lib.literalExpression ''
      [
        { name = "eDP-1"; width = 3840; height = 2160; scale = 2.0; }
        { name = "DP-7";  width = 3840; height = 2160; scale = 1.5; }
      ]
    '';
    type = lib.types.listOf outputType;
  };

  # hal.outputs with an `x` position added (logical pixels, left to right).
  options.hal.outputsPlaced = lib.mkOption {
    internal = true;
    readOnly = true;
    type = lib.types.listOf lib.types.attrs;
    default =
      (lib.foldl' (acc: o: {
          x = acc.x + builtins.floor (o.width / o.scale);
          list = acc.list ++ [(o // {inherit (acc) x;})];
        }) {
          x = 0;
          list = [];
        }
        config.hal.outputs).list;
  };
}
