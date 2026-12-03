{
  description = "Molune terminal file manager and mo companion";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      rust-overlay,
      flake-utils,
      ...
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ rust-overlay.overlays.default ];
        };
        toolchain = pkgs.rust-bin.stable.latest.default;
        rustPlatform = pkgs.makeRustPlatform {
          cargo = toolchain;
          rustc = toolchain;
        };

        rev = self.shortRev or self.dirtyShortRev or "dirty";
        date = self.lastModifiedDate or "19700101";
        version =
          (builtins.fromTOML (builtins.readFile ./Cargo.toml)).workspace.package.version
          + "pre${builtins.substring 0 8 date}_${rev}";
      in
      {
        packages = {
          molune-unwrapped = pkgs.callPackage ./nix/molune-unwrapped.nix {
            inherit
              version
              rev
              date
              rustPlatform
              ;
          };
          molune = pkgs.callPackage ./nix/molune.nix {
            inherit (self.packages.${system}) molune-unwrapped;
          };
          default = self.packages.${system}.molune;
        };

        apps.default = {
          type = "app";
          program = "${self.packages.${system}.molune}/bin/molune";
        };

        devShells = {
          default = pkgs.callPackage ./nix/shell.nix {
            inherit toolchain;
            inherit (self.packages.${system}) molune molune-unwrapped;
          };
        };

        formatter = pkgs.nixfmt-tree;
      }
    )
    // {
      overlays = {
        default = self.overlays.molune;
        molune = _: prev: {
          inherit (self.packages.${prev.stdenv.system}) molune molune-unwrapped;
        };
      };
    };
}
