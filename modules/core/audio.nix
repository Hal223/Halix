{
  config,
  lib,
  ...
}: {
  options.hal.audio.enable = lib.mkEnableOption "PipeWire audio" // {default = true;};

  config = lib.mkIf config.hal.audio.enable {
    # Enable sound with pipewire.
    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
  };
}
