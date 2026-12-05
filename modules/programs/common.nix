{
  config,
  pkgs,
  lib,
  ...
}: {
  options.hal.common.enable = lib.mkEnableOption "common desktop utilities and networking tools";

  config = lib.mkIf config.hal.common.enable {
    environment.systemPackages = with pkgs; [
      # Utilities
      obsidian
      keepassxc
      #exodus
      google-chrome
      chromium
      sshfs
      fuse3
      nixfmt
      alejandra
      pwvucontrol
      pywal16
      awww
      grim
      slurp
      wl-clipboard
      mako
      wofi

      # Networking
      nmap
      wireshark
      tcpdump
      dig
      netcat
      qbittorrent
      net-tools
      ethtool

      # System Utilities
      popsicle
      pciutils
      usbutils
      smartmontools
      vulnix

      qdirstat
      baobab
    ];
    systemd.user.services.awww-daemon = {
      description = "Awww Wallpaper Daemon";
      wantedBy = ["graphical-session.target"];
      partOf = ["graphical-session.target"];
      environment = {
        WAYLAND_DISPLAY = "wayland-1";
        XDG_RUNTIME_DIR = "/run/user/${toString config.hal.user.uid}";
      };
      serviceConfig = {
        ExecStart = "${pkgs.awww}/bin/awww-daemon";
        Restart = "on-failure";
      };
    };
  };
}
