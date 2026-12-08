{
  config,
  lib,
  pkgs,
  ...
}: {
  options.hal.audio = {
    enable = lib.mkEnableOption "PipeWire audio" // {default = true;};
    noiseSuppression.enable =
      lib.mkEnableOption "RNNoise-filtered virtual mic (\"Noise Canceling source\")"
      // {default = true;};
  };

  config = lib.mkIf config.hal.audio.enable {
    # Enable sound with pipewire.
    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;

      # Virtual source that runs the default mic through RNNoise.
      # Pick "Noise Canceling source" as the input device in apps (Discord, etc).
      extraConfig.pipewire."99-input-denoising" = lib.mkIf config.hal.audio.noiseSuppression.enable {
        "context.modules" = [
          {
            name = "libpipewire-module-filter-chain";
            args = {
              "node.description" = "Noise Canceling source";
              "media.name" = "Noise Canceling source";
              "filter.graph" = {
                nodes = [
                  {
                    type = "ladspa";
                    name = "rnnoise";
                    plugin = "${pkgs.rnnoise-plugin}/lib/ladspa/librnnoise_ladspa.so";
                    label = "noise_suppressor_mono";
                    control = {
                      "VAD Threshold (%)" = 50.0;
                      "VAD Grace Period (ms)" = 200;
                      "Retroactive VAD Grace (ms)" = 0;
                    };
                  }
                ];
              };
              "capture.props" = {
                "node.name" = "capture.rnnoise_source";
                "node.passive" = true;
                "audio.rate" = 48000;
              };
              "playback.props" = {
                "node.name" = "rnnoise_source";
                "media.class" = "Audio/Source";
                "audio.rate" = 48000;
              };
            };
          }
        ];
      };
    };
  };
}
