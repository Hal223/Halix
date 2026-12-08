# All feature toggles: grep -rh "options.hal" modules/  (run from the repo root)
# Framework Laptop 13 Pro (Intel Core Ultra Series 3 / Panther Lake, Arc B390).
{
  pkgs,
  lib,
  inputs,
  ...
}: {
  imports = [
    inputs.nixos-hardware.nixosModules.framework-intel-core-ultra-series3
    ./hardware-configuration.nix
    ../../profiles/laptop.nix
  ];

  networking.hostName = "framework";

  # Panther Lake / Xe3 is new: driver, power-management and audio (SOF) fixes
  # keep landing upstream, so track the newest kernel rather than the 6.18 LTS.
  boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;

  # Arc B390 is only driven by `xe` (nixos-hardware's Intel GPU module defaults
  # to i915). Panther Lake decodes through intel-media-driver (iHD) only, so skip
  # the legacy i965 driver; the module adds media-driver, vpl-gpu-rt and the
  # OpenCL/Level Zero compute runtime.
  hardware.intelgpu = {
    driver = "xe";
    vaapiDriver = "intel-media-driver";
  };

  # Features on top of the laptop profile
  hal = {
    docker.enable = true;
    steam.enable = true;
    media.discordSoftwareVideo = true; # Arc B390's hardware AV1 encode sends a corrupt (green) Discord camera stream.
    ollama = {
      enable = true;
      backend = "vulkan"; # Arc iGPU (shares system RAM)
    };
    sway.enable = true;
    # Monitors left to right, shared by sway and the Noctalia bar.
    # Change `scale` to adjust UI size per screen. Names: swaymsg -t get_outputs
    # $mod+p also as a temp edit
    outputs = [
      {
        name = "eDP-1"; # Framework 2.8K panel
        width = 2880;
        height = 1920;
        scale = 2.0;
      }
    ];
  };

  # ── Battery life ──────────────────────────────────────────────────────────
  # Idle: Noctalia ships every idle action disabled, so the panel never turned
  # off and the laptop never slept on its own. Times are seconds of inactivity.
  # (Pause it with caffeine: `noctalia msg caffeine-toggle`, or the bar widget.)
  # Lock at 10 min, then suspend at 15 min and hibernate 45 min later
  # (HibernateDelaySec below), so the machine is hibernated 1 h after going idle.
  hal.noctalia.settings.idle.behavior = {
    lock = {
      enabled = true;
      timeout = 600.0;
    };
    screen-off = {
      enabled = true;
      timeout = 630.0;
    };
    # The built-in Lock & Suspend preset only suspends; replaced by the custom
    # action below so idle sleep also goes on to hibernate.
    lock-and-suspend.enabled = false;
    suspend-then-hibernate = {
      enabled = true;
      kind = "custom";
      timeout = 900.0;
      command = "systemctl suspend-then-hibernate";
    };
  };

  # Lid closed on battery: suspend (s2idle), then hibernate after 45 min. Resumes
  # from the swap partition (34 GB, larger than the 30 GB of RAM). Plugged in, the
  # lid is ignored (services.nix).
  boot.resumeDevice = "/dev/disk/by-uuid/2ab2bb5d-3d9a-4fea-9ec9-070baefa7488";
  services.logind.settings.Login.HandleLidSwitch = "suspend-then-hibernate";
  systemd.sleep.settings.Sleep.HibernateDelaySec = "45min";

  # The 2.5 GbE expansion card (Realtek 0bda:8156) stays powered (~0.5 W+) even
  # with no cable; nixos-hardware only sets its autosuspend delay, so also
  # allow runtime suspend. It wakes again when a cable is plugged in.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="0bda", ATTR{idProduct}=="8156", ATTR{power/control}="auto"
  '';

  # Measure on battery: `sudo powertop` (Overview tab = per-process/device watts).
  environment.systemPackages = [pkgs.powertop];

  # Dotfiles: stow packages from ~/Dotfiles-halix into ~/
  hal.dotfiles.stowPackages = [];

  # Release this machine was first installed with. Do not change it on upgrades.
  system.stateVersion = "26.11";
}
