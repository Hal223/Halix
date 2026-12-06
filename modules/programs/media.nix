{
  config,
  pkgs,
  lib,
  ...
}: {
  options.hal.media = {
    enable = lib.mkEnableOption "media and chat applications";

    # Discord's voice engine encodes the camera as AV1 via VA-API, and on Arc B390
    # (Xe3, iHD) that stream is corrupt: remote viewers see green garbage while the
    # local preview looks fine. The in-app H.264 and hardware-acceleration toggles
    # don't cover this path, so hide the VA-API driver from Discord alone to force
    # software encoding. Enable per host only where the GPU is affected.
    discordSoftwareVideo = lib.mkEnableOption "software video encoding in Discord (hides VA-API from it)";
  };

  config = lib.mkIf config.hal.media.enable {
    environment.systemPackages = with pkgs; [
      # Discord 1.0.x dropped the legacy ~/.config/discord/<ver>/modules lookup, so
      # nixpkgs' build crashes with "Cannot find module 'discord_desktop_core'".
      # Point build_info.json at the bundled modules so it loads them directly.
      # Drop this once nixpkgs fixes the package.
      (discord.override {
        unwrappedDiscord = discord.unwrappedDiscord.overrideAttrs (old: {
          nativeBuildInputs = (old.nativeBuildInputs or []) ++ [jq];
          postInstall =
            (old.postInstall or "")
            + ''
              bi=$out/opt/Discord/resources/build_info.json
              jq --arg root "$out/opt/Discord/modules" \
                '. + {disableUpdater: true, localModulesRoot: $root}' "$bi" > "$bi.tmp"
              mv "$bi.tmp" "$bi"
            ''
            + lib.optionalString config.hal.media.discordSoftwareVideo ''
              wrapProgram $out/opt/Discord/Discord --set LIBVA_DRIVER_NAME none
            '';
        });
      })
      stoat-desktop
      webcord
      r2modman
      webcord
      spotify
      audacity
      vlc
      feh
    ];
  };
}
