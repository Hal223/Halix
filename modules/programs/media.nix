{
  config,
  pkgs,
  lib,
  ...
}: {
  options.hal.media.enable = lib.mkEnableOption "media and chat applications";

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
