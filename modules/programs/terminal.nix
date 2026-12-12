{
  config,
  pkgs,
  lib,
  ...
}: {
  options.hal.terminal.enable = lib.mkEnableOption "terminal tools, git config and shell aliases";

  config = lib.mkIf config.hal.terminal.enable {
    programs.git = {
      enable = true;
      config = {
        user = {
          name = "Holden Prather";
          email = "jprather223@gmail.com";
        };
        init = {
          defaultBranch = "main";
        };
        # Use gh's OAuth token for GitHub HTTPS remotes (works outside VS Code too).
        credential."https://github.com".helper = ["" "${pkgs.gh}/bin/gh auth git-credential"];
        credential."https://gist.github.com".helper = ["" "${pkgs.gh}/bin/gh auth git-credential"];
      };
    };

    environment.systemPackages = with pkgs; [
      # Terminal Emulators & Utilities
      ghostty
      superfile
      kitty
      wget
      vim
      gh
      file
      bat
      tree
      nitch # neofetch alternative
      fresh-editor
      btop
      cowsay
      claude-code

      # Nix/TUI helpers (the halix CLI bundles its own copies)
      gum # prompts / styling
      nix-output-monitor # live build progress (nom)
      nvd # package diff between generations
    ];

    environment.shellAliases = {
      sudo = "sudo ";
      ll = "ls -l";
      l = "ls -alh";
      ls = "ls --color=tty";
      nnano = "/run/current-system/sw/bin/nano";
      nano = "/run/current-system/sw/bin/fresh";
      ccat = "/run/current-system/sw/bin/cat";
      cat = "bat";
      yy = "yazi";
      # update / upgrade / cleanup aliases come from modules/programs/halix-cli.nix
      vscode = "code";
    };

    # Installs zsh properly (system zshrc, completions, /etc/shells entry)
    programs.zsh.enable = true;

    programs.bash = {
      interactiveShellInit = ''
        /run/current-system/sw/bin/nitch

        # Apply Pywal colors to new terminal instances (not under sway,
        # where Noctalia themes the terminals and these would override it)
        [ "$XDG_CURRENT_DESKTOP" != sway ] && [ -f ~/.cache/wal/sequences ] && cat ~/.cache/wal/sequences
      '';
    };
  };
}
