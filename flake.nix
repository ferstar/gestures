{
  description = "A fast libinput-based touchpad gestures program";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    flake-compat = {
      url = "github:edolstra/flake-compat";
      flake = false;
    };
    utils.url = "github:numtide/flake-utils";
    fenix.url = "github:nix-community/fenix";
    crane = {
      url = "github:ipetkov/crane";
    };
  };

  outputs = { nixpkgs, utils, fenix, crane, ... }:
  let 
    name = "gestures";
  in utils.lib.eachSystem
    [
      utils.lib.system.x86_64-linux
    ]
    (system:
      let
        # libloading 0.9 requires Rust 1.88. Pin its manifest independently of
        # the Fenix/nixpkgs revisions so system dependencies stay unchanged.
        toolchain = (fenix.packages.${system}.toolchainOf {
          channel = "1.88.0";
          sha256 = "431b7c5c0b9a511d8e31d29b378bbc74124e8521f14beb92d3a5a5f7e7e55449";
        }).toolchain;

        pkgs = import nixpkgs {
          inherit system;
        };

        craneLib = (crane.mkLib pkgs).overrideToolchain toolchain;

        buildInputs = with pkgs; [ libinput udev xdotool ];
        nativeBuildInputs = with pkgs; [ pkg-config makeWrapper ];
      in
      rec {
        packages = {
          ${name} = craneLib.buildPackage {
            pname = name;
            src = craneLib.cleanCargoSource ./.;
            cargoExtraArgs = "-p gestures";

            inherit buildInputs nativeBuildInputs;

            # Set runtime library paths
            runtimeDependencies = buildInputs;

            # Ensure dynamic libraries can be found at runtime
            postInstall = ''
              install -Dm644 ${./LICENSE} "$out/share/licenses/${name}/LICENSE"
              install -Dm644 ${./LICENSE.upstream} "$out/share/licenses/${name}/LICENSE.upstream"
              wrapProgram $out/bin/${name} \
                --prefix LD_LIBRARY_PATH : ${pkgs.lib.makeLibraryPath buildInputs}
            '';
          };
          default = packages.${name};
        };

        apps = {
          ${name} = utils.lib.mkApp {
            inherit name;
            drv = packages.${name};
          };
          default = apps.${name};
        };

        devShells.default = craneLib.devShell {
          inherit buildInputs;
          nativeBuildInputs = nativeBuildInputs ++ [ toolchain pkgs.nixpkgs-fmt ];
          RUST_SRC_PATH = "${toolchain}/lib/rustlib/src/rust/library";
        };
      }
    );
}
