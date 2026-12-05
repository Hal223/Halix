# Local AI stack for halix (RX 7900 XTX, 24 GB VRAM, ROCm):
#   Ollama  — model server, OpenAI-compatible API on http://127.0.0.1:11434
#   Hermes  — Nous Research agent with persistent memory (CLI only, state in ~/.hermes)
{
  config,
  pkgs,
  lib,
  inputs,
  ...
}: let
  # Hermes refuses context windows under 64k; use the same value in `hermes model`.
  # 128k was tested with qwen3.8:27b: ~22.3 GB on the GPU + the desktop maxes out
  # the 24 GB card. 64k leaves ~4 GB headroom.
  contextLength = 65536;
  # Model `ai on` preloads; keep in sync with model.default in ~/.hermes/config.yaml.
  mainModel = "qwen3.8:27b";
  # `ai on|off|restart|status`: toggle the stack to free the GPU for games.
  ai = pkgs.writeShellApplication {
    name = "ai";
    runtimeInputs = [
      config.services.ollama.package
      hermes-agent
      pkgs.coreutils
      pkgs.curl
      pkgs.gawk
      pkgs.gnugrep
      pkgs.gnused
      pkgs.systemd
    ];
    text = "export AI_MODEL=${lib.escapeShellArg mainModel}\n" + builtins.readFile ../../scripts/ai.sh;
  };
  # Upstream "full" build + Piper for fully local text-to-speech (/voice).
  hermes-base = inputs.hermes-agent.packages.${pkgs.stdenv.hostPlatform.system}.default.override {
    extraDependencyGroups = ["piper"];
  };
  # sounddevice finds PortAudio via ctypes.util.find_library, which can't see
  # Nix store libs; put PortAudio on LD_LIBRARY_PATH (and `ld` on PATH, which
  # find_library uses to search it) so /voice can open the microphone.
  hermes-agent = pkgs.symlinkJoin {
    name = "hermes-agent-voice";
    paths = [hermes-base];
    nativeBuildInputs = [pkgs.makeWrapper];
    postBuild = ''
      for bin in $out/bin/*; do
        wrapProgram "$bin" \
          --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [pkgs.portaudio]} \
          --suffix PATH : ${lib.makeBinPath [pkgs.binutils]}
      done
    '';
  };
in {
  options.hal.ollama = {
    enable = lib.mkEnableOption "Ollama + Hermes Agent local AI stack";
    backend = lib.mkOption {
      type = lib.types.enum ["rocm" "vulkan" "cpu"];
      default = "rocm";
      description = ''
        GPU backend: rocm (AMD dGPU, e.g. halix's RX 7900 XTX), vulkan (Intel Arc
        iGPU, e.g. the Framework 13 Pro) or cpu.
      '';
    };
  };

  config = lib.mkIf config.hal.ollama.enable {
    # Load amdgpu in stage 1 so the GPU's compute (KFD) node exists before
    # ollama.service starts. Otherwise ollama probes GPUs ~150 ms too early at
    # boot, finds none, and silently runs everything on the CPU.
    hardware.amdgpu.initrd.enable = config.hal.ollama.backend == "rocm";

    services.ollama = {
      enable = true;
      # Navi 31 (gfx1100) is natively supported by ROCm: no rocmOverrideGfx needed.
      package =
        {
          rocm = pkgs.ollama-rocm;
          vulkan = pkgs.ollama-vulkan;
          cpu = pkgs.ollama;
        }.${
          config.hal.ollama.backend
        };
      host = "127.0.0.1"; # localhost only; use Tailscale/SSH tunnel for remote access

      # Pulled automatically after ollama.service starts. Benchmarked on this
      # machine at 64k ctx (2026-12-01) against gemma4:31b and qwen3:30b-instruct.
      loadModels = [
        # Main Hermes model. Dense 27B, hybrid attention (small KV cache): ~20 GB
        # at 64k, 100% GPU. ~46 tok/s out, ~925 tok/s prompt. Best tool calling
        # in testing; thinking toggles cleanly (false/low/medium/xhigh); vision.
        mainModel
        # Fast fallback (MoE): ~12 GB, ~138 tok/s out, ~4900 tok/s prompt.
        # Weaker at choosing tools (skipped the memory tool in testing).
        "gpt-oss:20b"
        # Rejected: gemma4:31b (24.2/24.5 GB used with the desktop, slower
        # prompt, 5/6 tool calls); qwen3:30b (Thinking build leaks reasoning into
        # replies when Hermes asks for none).
      ];

      environmentVariables =
        lib.optionalAttrs (config.hal.ollama.backend == "vulkan") {
          OLLAMA_VULKAN = "1"; # Vulkan backend is opt-in in some Ollama releases
        }
        // {
          OLLAMA_CONTEXT_LENGTH = toString contextLength;
          # Flash attention + 8-bit KV cache halve context VRAM, ~no quality loss.
          OLLAMA_FLASH_ATTENTION = "1";
          OLLAMA_KV_CACHE_TYPE = "q8_0";
          # One model, one request slot: parallel slots multiply KV cache size,
          # and two big models can't share 24 GB.
          OLLAMA_MAX_LOADED_MODELS = "1";
          OLLAMA_NUM_PARALLEL = "1";
          # Keep the model warm between agent turns, but free VRAM for games after.
          OLLAMA_KEEP_ALIVE = "30m";
        };
    };

    # Hermes Agent CLI only (no gateway service). The upstream NixOS module's
    # group-writable state dir (2770) is rejected by the CLI's own safety check,
    # so Hermes manages ~/.hermes itself (config, memories, skills, sessions).
    #
    # First-time setup (once per machine/user; saved to ~/.hermes/config.yaml):
    #   1. Check Ollama is on the GPU, not the CPU:
    #        journalctl -u ollama -b | grep "inference compute"   # want library=ROCm
    #      If it says library=cpu: sudo systemctl restart ollama
    #   2. Make sure the models are pulled (loadModels can miss if the network
    #      isn't up at boot):  ollama list   /   ollama pull qwen3.8:27b
    #   3. Run `hermes model` → "Custom endpoint (self-hosted / VLLM / etc.)":
    #        Base URL:        http://127.0.0.1:11434/v1
    #        API key:         (leave blank)
    #        Model:           qwen3.8:27b   (or gpt-oss:20b for speed)
    #        Context length:  65536         (must match contextLength above; Hermes needs >= 64k)
    #   4. Turn off the tool_search bridge. Local models misuse its `tool_call`
    #      meta-tool (shows as "✗ Unnamed call [error]"); this exposes all tools directly:
    #        hermes config set tools.tool_search.enabled off
    #   5. Voice (/voice), fully local — default TTS "edge" is Microsoft's cloud:
    #        hermes config set tts.provider piper        # local TTS, voice downloads on first use
    #        hermes config set stt.provider local        # faster-whisper on the CPU
    #        hermes config set stt.local.model small     # tiny/base/small/medium/turbo
    #   6. Run `hermes`. Switch models in-session with /model.
    #      Optional, for Telegram/Discord/cron: `hermes gateway setup`, then
    #      `hermes gateway install` (systemd user service owned by you).
    environment.systemPackages = [hermes-agent ai];

    environment.shellAliases = {
      game = "ai off"; # free the GPU for gaming
      ai-on = "ai on";
    };

    # Let the primary user start/stop/restart Ollama without a password (used by
    # `ai`). Scoped to these two units only.
    security.polkit.enable = true;
    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (action.id == "org.freedesktop.systemd1.manage-units" &&
            (action.lookup("unit") == "ollama.service" ||
             action.lookup("unit") == "ollama-model-loader.service") &&
            ["start", "stop", "restart"].indexOf(action.lookup("verb")) >= 0 &&
            subject.user == "${config.hal.user.name}") {
          return polkit.Result.YES;
        }
      });
    '';
  };
}
