# nebula-nix — flake NixOS minimale per nebula (Dell Optiplex 3050)
# Repo dedicato a nebula: layout hosts/nebula + modules + secrets + k8s/
{
  description = "nebula — NixOS baremetal";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{ self, nixpkgs, nixpkgs-unstable, sops-nix, disko, impermanence, ... }:
    let
      versioning = import ./flake/versioning.nix inputs;
    in
    {
      nixosConfigurations.nebula = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {
          unstable = nixpkgs-unstable.legacyPackages.x86_64-linux;
        };
        modules = [
          ./hosts/nebula
          sops-nix.nixosModules.sops
          disko.nixosModules.disko
          impermanence.nixosModules.impermanence
        ];
      };

      apps = versioning.apps;
      checks = versioning.checks;
    };
}
