{
  description = "Halix NixOS configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";

    yazi-plugins = {
      url = "github:yazi-rs/plugins";
      flake = false;
    };

    nixos-hardware.url = "github:NixOS/nixos-hardware/master";

    # Noctalia shell (prebuilt bar/launcher/notifications for sway).
    # cachix branch + no follows = binary cache hits.
    noctalia.url = "github:noctalia-dev/noctalia/cachix";

    wrappers.url = "github:Lassulus/wrappers";

    # Every VS Code Marketplace / Open VSX extension as a Nix package
    nix-vscode-extensions = {
      url = "github:nix-community/nix-vscode-extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Hermes Agent (Nous Research): local agent with persistent memory.
    # No `follows`: it patches patchelf 0.19.x, but our nixpkgs ships 0.15.2,
    # so it must build against its own pinned nixpkgs.
    hermes-agent.url = "github:NousResearch/hermes-agent";

    # Secure boot: signs systemd-boot + UKIs with our own keys (hal.boot.secureBoot).
    lanzaboote = {
      url = "github:nix-community/lanzaboote";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    nixos-hardware,
    ...
  } @ inputs: let
    system = "x86_64-linux";
    pkgs = nixpkgs.legacyPackages.${system};
    lib = nixpkgs.lib;

    # Every directory under ./hosts is a host (scripts/bootstrap.sh adds new ones).
    hosts = lib.attrNames (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./hosts));

    # Every host gets the full module tree; features are toggled via hal.*.enable.
    # ./modules goes after the host file to keep module merge order as before.
    mkHost = name:
      nixpkgs.lib.nixosSystem {
        specialArgs = {inherit inputs;};
        modules = [
          (./hosts + "/${name}/configuration.nix")
          inputs.lanzaboote.nixosModules.lanzaboote
          ./modules
        ];
      };
  in {
    nixosConfigurations = lib.genAttrs hosts mkHost;

    formatter.${system} = pkgs.alejandra;
  };
}
