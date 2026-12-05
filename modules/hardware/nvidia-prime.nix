{
  config,
  lib,
  ...
}: let
  cfg = config.hal.nvidiaPrime;
in {
  options.hal.nvidiaPrime = {
    enable = lib.mkEnableOption "NVIDIA proprietary driver with Intel PRIME offload";

    intelBusId = lib.mkOption {
      type = lib.types.str;
      example = "PCI:0:2:0";
      description = "PCI bus ID of the Intel iGPU (see `lspci`, converted to PCI:b:d:f decimal).";
    };

    nvidiaBusId = lib.mkOption {
      type = lib.types.str;
      example = "PCI:1:0:0";
      description = "PCI bus ID of the NVIDIA dGPU (see `lspci`, converted to PCI:b:d:f decimal).";
    };
  };

  config = lib.mkIf cfg.enable {
    services.xserver.videoDrivers = ["nvidia"];

    hardware.nvidia = {
      modesetting.enable = true;
      powerManagement = {
        enable = true;
        finegrained = true; # Powers off the dGPU when idle to save battery
      };
      open = false; # Proprietary drivers recommended for mobile Ampere workstation GPUs
      nvidiaSettings = true;
      prime = {
        offload = {
          enable = true;
          enableOffloadCmd = true; # Adds `nvidia-offload` CLI wrapper
        };
        intelBusId = cfg.intelBusId;
        nvidiaBusId = cfg.nvidiaBusId;
      };
    };
  };
}
