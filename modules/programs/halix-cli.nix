{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.hal.halixCli;

  # scripts/halix.sh packaged with its dependencies on PATH; shellcheck runs at build time.
  halix = pkgs.writeShellApplication {
    name = "halix";
    runtimeInputs = with pkgs; [
      alejandra
      coreutils
      git
      gnugrep
      gnused
      gum
      less
      config.programs.nh.package
    ];
    text = builtins.readFile ../../scripts/halix.sh;
  };
in {
  options.hal.halixCli = {
    enable = lib.mkEnableOption "the `halix` update/upgrade/clean CLI (built on nh)";

    flakePath = lib.mkOption {
      type = lib.types.str;
      default = "/home/${config.hal.user.name}/Halix";
      defaultText = lib.literalExpression ''"/home/''${config.hal.user.name}/Halix"'';
      description = "Location of this flake checkout; exported as NH_FLAKE.";
    };
  };

  config = lib.mkIf cfg.enable {
    # nh: nom build progress, package diffs, sudo only for activation
    programs.nh = {
      enable = true;
      flake = cfg.flakePath;
      # Weekly background GC; `halix clean` does the same on demand.
      clean = {
        enable = true;
        extraArgs = "--keep-since 30d --keep 5";
      };
    };

    environment.systemPackages = [halix];

    environment.shellAliases = {
      update = "halix update";
      upgrade = "halix upgrade";
      cleanup = "halix clean";
    };
  };
}
