# Noctalia shell: prebuilt bar, launcher, notifications and control center.
# Enabled automatically when sway is on.
{
  config,
  pkgs,
  inputs,
  lib,
  ...
}: let
  enabled = config.hal.sway.enable;

  # Noctalia system defaults (/etc/xdg/noctalia). User GUI changes in
  # ~/.local/state/noctalia/settings.toml still win over these.
  tomlFormat = pkgs.formats.toml {};
  cfg = config.hal.noctalia;
  # Templates that follow other modules (Steam's needs the Millennium build).
  communityTemplates = cfg.templates.community ++ lib.optional config.hal.steam.enable "steam";
  templatesDir = "${config.programs.noctalia.package}/share/noctalia/assets/templates";

  # Apply the regenerated border colors to the running sway without a
  # `swaymsg reload`. A reload re-applies every input block, so XWayland
  # recompiles its keymap once per keyboard device (~50 xkbcomp runs here),
  # which froze XWayland games every time the wallpaper rotated (30 min) and
  # reset keyboard/lock-key state. `set` and `client.*` work at runtime.
  applySwayColors = pkgs.writeShellScript "noctalia-apply-sway-colors" ''
    f="''${XDG_CONFIG_HOME:-$HOME/.config}/sway/noctalia"
    [ -f "$f" ] || exit 0
    cmds=$(grep -Ev '^[[:space:]]*(#|$)' "$f" | paste -sd ';')
    [ -n "$cmds" ] && exec swaymsg -- "$cmds" >/dev/null
  '';

  settings =
    lib.recursiveUpdate {
      # Push the shell's color scheme (wallpaper or palette) to other apps.
      theme.templates = {
        enable_builtin_templates = true;
        builtin_ids = cfg.templates.builtin;
        enable_community_templates = communityTemplates != [];
        community_ids = communityTemplates;
        # Sway border colors. Replaces the built-in "sway" template, whose
        # hook expects ~/.config/sway/config (ours is baked into the store);
        # the sway config includes ~/.config/sway/noctalia instead.
        user = lib.optionalAttrs config.hal.sway.enable {
          sway-borders = {
            input_path = "${templatesDir}/sway/sway";
            output_path = "$XDG_CONFIG_HOME/sway/noctalia";
            post_hook = "${applySwayColors}";
          };
        };
      };

      # 12-hour clock (default is "{:%H:%M}"); std::format chrono syntax.
      shell.time_format = "{:%I:%M %p}";
      # The bar clock has its own built-in "{:%H:%M}" and ignores the above.
      widget.clock = {
        type = "clock";
        format = "{:%I:%M %p}";
      };

      bar.default.monitor = lib.listToAttrs (map (o:
        lib.nameValuePair o.name {
          match = o.name;
          scale = o.barScale;
        }) (lib.filter (o: o.barScale != null) config.hal.outputs));
    }
    cfg.settings;
in {
  # The Noctalia module only declares options; it does nothing until enabled below.
  imports = [inputs.noctalia.nixosModules.default];

  options.hal.noctalia.templates = {
    builtin = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = ["gtk3" "gtk4" "qt" "ghostty" "kitty" "btop"];
      description = "Built-in Noctalia color templates (list: noctalia theme --list-templates).";
    };
    community = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = ["pywalfox" "bat" "obsidian" "vscode"];
      description = "Community Noctalia color templates (fetched from api.noctalia.dev).";
    };
  };

  options.hal.noctalia.settings = lib.mkOption {
    type = tomlFormat.type;
    default = {};
    example = lib.literalExpression ''
      {
        bar.default.thickness = 40;
        accessibility.ui_scale = 1.1; # panels / launcher / control center
      }
    '';
    description = "Extra Noctalia config written to /etc/xdg/noctalia/config.toml.";
  };

  config = lib.mkIf enabled {
    programs.noctalia = {
      enable = true;
      recommendedServices.enable = true; # NetworkManager, Bluetooth, UPower, power profiles
    };

    # Theme targets for the GTK and Qt templates.
    environment.systemPackages = with pkgs; [
      adw-gtk3 # GTK3 theme the gtk3 template recolors
      glib # gsettings, used by the gtk template to select adw-gtk3
      libsForQt5.qt5ct
      qt6Packages.qt6ct # pick the "noctalia" color scheme once in qt6ct
    ];

    environment.etc."xdg/noctalia/config.toml".source =
      tomlFormat.generate "noctalia-config.toml" settings;

    nix.settings = {
      extra-substituters = ["https://noctalia.cachix.org"];
      extra-trusted-public-keys = ["noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="];
    };
  };
}
