{
  description = "Nix for macOS configuration";

  inputs = {
    nixpkgs-darwin.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    # nixpkgs 26.11 dropped x86_64-darwin, so inputs iterating nix-systems/default throw on it.
    # https://nixos.org/manual/nixpkgs/unstable/release-notes#x86_64-darwin-26.11
    systems = {
      url = "path:./nix/systems";
      flake = false;
    };

    # git 2.54.0 SIGTRAPs scanning untracked files with long unicode names; drop once fixed.
    nixpkgs-stable.url = "github:nixos/nixpkgs/nixos-25.05";

    nixpkgs-claude.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    darwin = {
      url = "github:lnl7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
      inputs.systems.follows = "systems";
    };

    neru = {
      url = "github:y3owk1n/neru";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    # 0.9.4+ `--remote` needs the SSH exit code, which Tailscale SSH on macOS drops.
    # https://github.com/tailscale/tailscale/issues/18256
    herdr = {
      url = "github:ogulcancelik/herdr/v0.9.3";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    hunk = {
      url = "github:modem-dev/hunk";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
      # Nix 2.27 looks up `flake:bun2nix` in the registry for a nested override unless the url is set.
      inputs.bun2nix.url = "github:nix-community/bun2nix";
      inputs.bun2nix.inputs.systems.follows = "systems";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
      inputs.home-manager.follows = "home-manager";
    };

    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    hermes-agent.url = "github:NousResearch/hermes-agent";

    ghostty-cursor-shaders = {
      url = "github:sahaj-b/ghostty-cursor-shaders";
      flake = false;
    };

    nixpkgs-nixos.url = "github:nixos/nixpkgs/nixos-unstable";

    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    dms = {
      url = "github:AvengeMedia/DankMaterialShell/stable";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    # The greeter left the DMS flake for its own repo, so `dms` alone no longer provides it.
    dms-greeter = {
      url = "github:duxlabs-dev/dux-greeter";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    wayvibes = {
      url = "github:sahaj-b/wayvibes";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    nix-hazkey = {
      url = "github:aster-void/nix-hazkey";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs = inputs @ {
    self,
    nixpkgs-darwin,
    darwin,
    home-manager,
    ...
  }: let
    username = "treo";
    system = "aarch64-darwin";

    mkDarwinConfig = hostname: let
      specialArgs =
        inputs
        // {
          inherit username hostname;
        };
    in
      darwin.lib.darwinSystem {
        inherit system specialArgs;
        modules = [
          {
            nixpkgs.overlays = [
              inputs.neru.overlays.default
              inputs.herdr.overlays.default
              # `packages.<system>` would use that flake's own nixpkgs, where our allowUnfree does not apply.
              inputs.firefox-addons.overlays.default
            ];
          }

          ./hosts/${hostname}.nix

          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "hm-backup";
            home-manager.extraSpecialArgs = specialArgs;
          }
        ];
      };

    mkNixosConfig = hostname: system: let
      specialArgs =
        inputs
        // {
          inherit username hostname;
        };
    in
      inputs.nixpkgs-nixos.lib.nixosSystem {
        inherit system specialArgs;
        modules = [
          {
            nixpkgs.overlays = [
              inputs.herdr.overlays.default
              inputs.firefox-addons.overlays.default
            ];
          }
          ./hosts/${hostname}.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "hm-backup";
            home-manager.extraSpecialArgs = specialArgs;
          }
        ];
      };
  in {
    nixosConfigurations = {
      x1nano = mkNixosConfig "x1nano" "x86_64-linux";
    };

    darwinConfigurations = {
      ogasawara = mkDarwinConfig "ogasawara";
      tanegashima = mkDarwinConfig "tanegashima";
      dejima = mkDarwinConfig "dejima";
    };

    homeModules.tmux = import ./modules/apps/tmux/home.nix;

    homeModules.forge = import ./modules/base/forge/home.nix;

    nixosModules.claude-managed-settings = import ./modules/apps/claude/nixos.nix;

    sshKeys = import ./keys.nix;

    formatter.${system} = nixpkgs-darwin.legacyPackages.${system}.alejandra;

    checks = nixpkgs-darwin.lib.genAttrs (import ./nix/systems) (checkSystem:
      import ./nix/checks {
        inherit self;
        pkgs = nixpkgs-darwin.legacyPackages.${checkSystem};
      });
  };
}
