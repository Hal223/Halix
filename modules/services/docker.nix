{
  config,
  lib,
  ...
}: {
  options.hal.docker.enable = lib.mkEnableOption "Docker";

  config = lib.mkIf config.hal.docker.enable {
    virtualisation.docker.enable = true;

    # Only grant the (root-equivalent) docker group on hosts that run Docker
    users.users.${config.hal.user.name}.extraGroups = ["docker"];
  };
}
