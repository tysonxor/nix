{
  description = "nix-darwin system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
    # Pi coding agent, latest release (nixpkgs lags well behind). `stable`
    # tracks the newest tagged release; flake.lock pins the exact rev.
    pi.url = "github:earendil-works/pi/stable";
    pi.inputs.nixpkgs.follows = "nixpkgs"; # dedupe closure; drop if it breaks the build
  };

  outputs = inputs@{ self, nix-darwin, nixpkgs, home-manager, ... }:
  let
    # not all unfree packages — least privilege.
    guestPkgs = import nixpkgs {
      system = "aarch64-linux";
      # Override the (stale) nixpkgs pi-coding-agent with the upstream flake's
      # latest release. guests.nix references `pi-coding-agent` via `with pkgs`,
      # so this swap needs no change there.
      overlays = [
        (final: prev: { pi-coding-agent = inputs.pi.packages.${prev.system}.default; })
      ];
      config.allowUnfreePredicate = pkg:
        builtins.elem (nixpkgs.lib.getName pkg) [ "claude-code" "terraform" ];
    };

    # every vm-configs/*.nix is a guest identity / target
    guestFiles = builtins.attrNames (
      nixpkgs.lib.filterAttrs
        (name: type:
          type == "regular" && nixpkgs.lib.hasSuffix ".nix" name)
        (builtins.readDir ./vm-configs)
    );

    mkGuest = name: file:
      home-manager.lib.homeManagerConfiguration {
        pkgs = guestPkgs;
        # vmName lets guests.nix build a `rebuild` alias for THIS flake target.
        extraSpecialArgs = { vmName = name; };
        modules = [
          # sops-nix home-manager module: no-op unless a guest declares
          # sops.secrets, so un-migrated guests (personal, dummy-podman) are
          # unaffected and need no age key.
          inputs.sops-nix.homeManagerModules.sops
          (./vm-configs + "/${file}")
        ];
      };

    # personal.nix -> "personal", acme.nix -> "acme"
    guestConfigs = nixpkgs.lib.listToAttrs (
      map (file:
        let n = nixpkgs.lib.removeSuffix ".nix" file; in {
          name = n;
          value = mkGuest n file;
        }) guestFiles
    );
  in
  {
    darwinConfigurations."mac" = nix-darwin.lib.darwinSystem {
      specialArgs = { inherit self; };
      modules = [
        ./system.nix
        home-manager.darwinModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.users.tyson = import ./home.nix;
        }
      ];
    };

    homeConfigurations = guestConfigs;
  };
}
