{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    nixpkgs,
    flake-utils,
    rust-overlay,
    ...
  }:
    flake-utils.lib.eachDefaultSystem (
      system: let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [rust-overlay.overlays.default];
        };
        lib = pkgs.lib;

        custom-rust-bin = pkgs.rust-bin.fromRustupToolchainFile ./rust-toolchain.toml;
        rustPlatform = pkgs.makeRustPlatform {
          cargo = custom-rust-bin;
          rustc = custom-rust-bin;
        };

        version = "0.1.0";
        src = pkgs.fetchFromGitHub {
          owner = "togatoga";
          repo = "karukan";
          rev = "929944158d1a44e10e50ce7a8acca11504bb72fe";
          hash = "sha256-ASHFwg2y5VnFkvz60y7J+IOjNNDQ9GKKT6z0f4kFnzU=";
        };

        dict = pkgs.fetchzip {
          url = "https://github.com/togatoga/karukan/releases/download/v0.1.0/dict.tgz";
          hash = "sha256-gWUZH3FQfuksslb/AqUvBU0OVFe9DMg0+8SpGHlASqA=";
          stripRoot = false;
        };

        karukan = rustPlatform.buildRustPackage {
          inherit src version;
          pname = "karukan";

          cargoLock.lockFile = "${src}/Cargo.lock";

          nativeBuildInputs = with pkgs; [rustPlatform.bindgenHook cmake];

          outputs = ["out" "outSrc"];
          postInstall = ''
            mkdir -p $outSrc
            cp -r --no-preserve=mode . $outSrc

            mv $outSrc/target/${pkgs.stdenv.hostPlatform.config}/release $outSrc/target/release
          '';

          doCheck = false;
        };

        fcitx5-karukan = pkgs.stdenv.mkDerivation rec {
          inherit version;
          pname = "fcitx5-karukan";
          src = karukan.outSrc;
          sourceRoot = "${src.name}-outSrc/karukan-fcitx5/fcitx5-addon";

          postPatch = ''
            substituteInPlace CMakeLists.txt \
              --replace-fail 'find_program(CARGO cargo REQUIRED)' "" \
              --replace ${lib.escapeShellArg "\${CARGO}"} "${pkgs.coreutils}/bin/true"
          '';

          nativeBuildInputs = with pkgs; [
            cmake
            pkg-config
          ];
          buildInputs = with pkgs; [
            kdePackages.extra-cmake-modules
            fcitx5
            libxkbcommon
          ];
        };
      in {
        packages = {
          inherit karukan fcitx5-karukan dict;
        };
      }
    );
}
