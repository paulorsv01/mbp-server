{
  inputs.server.url = "github:paulorsv01/mbp-server";
  inputs.nixpkgs.follows = "server/nixpkgs";
  outputs = { server, nixpkgs, ... }: {
    nixosConfigurations.mbp-server = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./hardware-configuration.nix
        ./site.nix
        server.nixosModules.default
        server.nixosModules.macbook
        { system.stateVersion = "26.11"; }
      ];
    };
  };
}
