{
  config,
  lib,
  ...
}: {
  options.hal.nix.enable = lib.mkEnableOption "shared Nix settings (flakes, unfree packages)" // {default = true;};

  config = lib.mkIf config.hal.nix.enable {
    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];

    nixpkgs.config.allowUnfree = true;
  };
}
