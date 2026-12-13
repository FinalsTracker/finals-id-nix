{
  description = "finals.id desktop companion app for NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      sources = builtins.fromJSON (builtins.readFile ./sources.json);
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
    in
    {
      packages = forAllSystems (system: rec {
        # Default: the .deb, unpacked and patched against nixpkgs libraries.
        finals-id = (pkgsFor system).callPackage ./package.nix { inherit sources; };
        # Fallback: the AppImage in an FHS wrapper. It keeps the bundled libraries.
        appimage = (pkgsFor system).callPackage ./appimage.nix { inherit sources; };
        default = finals-id;
      });

      overlays.default = final: _prev: {
        finals-id = final.callPackage ./package.nix { inherit sources; };
        finals-id-appimage = final.callPackage ./appimage.nix { inherit sources; };
      };

      nixosModules.default = import ./module.nix self;

      formatter = forAllSystems (system: (pkgsFor system).nixfmt-tree);
    };
}
