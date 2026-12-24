{
  description = "Declarative NixOS configuration for a home server";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  inputs.kx-bridge = {
    url = "github:paulorsv01/kx-bridge";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, kx-bridge }:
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
      nixosModules.default.imports = [ ./modules kx-bridge.nixosModules.default ];
      nixosModules.macbook = ./modules/macbook.nix;
      nixosModules.agent-meter = ./modules/agent-meter.nix;
      checks.${system} = {
        runtime = nixpkgs.legacyPackages.${system}.testers.runNixOSTest (import ./tests/server.nix self);
        server = testHost.config.system.build.toplevel;
      };
    };
}
