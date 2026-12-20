{
  description = "Declarative NixOS configuration for a home server";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      testHost = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          self.nixosModules.default
          self.nixosModules.macbook
          ./examples/site.nix
          {
            fileSystems."/" = { device = "/dev/disk/by-label/root"; fsType = "ext4"; };
            fileSystems."/boot" = { device = "/dev/disk/by-label/ESP"; fsType = "vfat"; };
            system.stateVersion = "26.11";
          }
        ];
      };
    in {
      nixosModules.default = ./modules;
      nixosModules.macbook = ./modules/macbook.nix;
      nixosModules.agent-meter = ./modules/agent-meter.nix;
      checks.${system} = {
        runtime = nixpkgs.legacyPackages.${system}.testers.runNixOSTest (import ./tests/server.nix);
        server = testHost.config.system.build.toplevel;
      };
    };
}
