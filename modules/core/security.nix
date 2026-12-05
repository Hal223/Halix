{
  config,
  lib,
  pkgs,
  ...
}: {
  options.hal.security.enable = lib.mkEnableOption "GNOME keyring and SSH askpass" // {default = true;};

  config = lib.mkIf config.hal.security.enable {
    services.gnome.gnome-keyring.enable = true;
    programs.seahorse.enable = true;

    environment.variables = {
      SSH_ASKPASS = "${pkgs.seahorse}/libexec/seahorse/ssh-askpass";
      SSH_ASKPASS_REQUIRE = "force";
    };
  };
}
