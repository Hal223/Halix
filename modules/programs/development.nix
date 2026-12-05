{
  config,
  pkgs,
  lib,
  inputs,
  ...
}: let
  # Marketplace extensions, addressed by ID: marketplace.<publisher>.<name>
  # (via the overlay so the system's nixpkgs config, e.g. allowUnfree, applies)
  marketplace = (pkgs.nix-vscode-extensions.forVSCodeVersion pkgs.vscode.version).vscode-marketplace;

  # Noctalia's "vscode" community template recolors this extension's theme
  # file to match the wallpaper, but our copy lives in the read-only store.
  # Point that file at the (writable) path the template renders to instead;
  # the extension watches it, so VS Code repaints live.
  noctaliaTheme = marketplace.noctalia.noctaliatheme.overrideAttrs (old: {
    postInstall =
      (old.postInstall or "")
      + ''
        ln -sf ${lib.escapeShellArg "${config.users.users.${config.hal.user.name}.home}/.vscode/extensions/noctalia.noctaliatheme-0.0.5/themes/NoctaliaTheme-color-theme.json"} \
          "$out/share/vscode/extensions/noctalia.noctaliatheme/themes/NoctaliaTheme-color-theme.json"
      '';
  });

  # VS Code has no system-wide settings file, so merge these keys into the
  # user's settings.json at login. Other keys (and later UI changes to keys
  # not listed here) are kept; listed keys are reset to these values.
  settingsJson = (pkgs.formats.json {}).generate "vscode-settings.json" config.hal.development.vscodeSettings;
  applySettings = pkgs.writeShellScript "vscode-apply-settings" ''
    f="$HOME/.config/Code/User/settings.json"
    mkdir -p "$(dirname "$f")"
    [ -s "$f" ] || echo '{}' > "$f"
    # jq can't read JSONC (comments/trailing commas); leave the file alone then.
    if tmp=$(${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$f" ${settingsJson}); then
      printf '%s\n' "$tmp" > "$f"
    else
      echo "vscode-apply-settings: $f is not plain JSON; not changed" >&2
      exit 1
    fi
  '';
in {
  options.hal.development.enable = lib.mkEnableOption "VS Code and language toolchains";

  options.hal.development.vscodeSettings = lib.mkOption {
    type = (pkgs.formats.json {}).type;
    default = {
      # Recolored by Noctalia's "vscode" template (see noctaliaTheme above).
      "workbench.colorTheme" = "NoctaliaTheme";
    };
    description = "VS Code user settings enforced at login (merged into settings.json).";
  };

  config = lib.mkIf config.hal.development.enable {
    nixpkgs.overlays = [inputs.nix-vscode-extensions.overlays.default];

    # Fix vscode error
    programs.direnv.enable = true;

    environment.systemPackages = with pkgs; [
      (vscode-with-extensions.override {
        vscodeExtensions = with marketplace; [
          anthropic.claude-code
          yile-ou.paddy-color-theme
          yzhang.markdown-all-in-one
          jnoortheen.nix-ide
          noctaliaTheme
        ];
      })
      nodejs_24
      python315
      go
      gopls
      gotools
      gcc
    ];

    systemd.user.services.vscode-settings = {
      description = "Apply Nix-managed VS Code settings";
      wantedBy = ["default.target"];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = applySettings;
      };
    };
  };
}
