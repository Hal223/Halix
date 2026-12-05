{
  config,
  inputs,
  lib,
  ...
}: {
  options.hal.hermesDesktop.enable = lib.mkEnableOption "the Hermes Desktop GUI app";

  config = lib.mkIf config.hal.hermesDesktop.enable {
    environment.systemPackages = [inputs.hermes-agent.packages."x86_64-linux".desktop];
  };
}
