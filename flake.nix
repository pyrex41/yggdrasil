{
  description = "Yggdrasil — Shen tree-shaker (Shen -> portable KLambda) with 3 stage-1 hosts";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    shen-jit = {
      url = "github:tizoc/shen-jit";
      flake = false;
    };
    shen-wasm = {
      url = "github:pyrex41/shen-wasm";
      flake = false;
    };
    shen-scheme = {
      url = "github:tizoc/shen-scheme";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, shen-jit, shen-wasm, shen-scheme }:
    let
      systems = [ "aarch64-darwin" "aarch64-linux" "x86_64-linux" ];
      each = f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});

      tools = pkgs: with pkgs; [
        go_1_27
        git
        gnumake
        clang
        nodejs_22
        chez
        jq
        souffle
      ];

      # Build tizoc/shen-jit from its git flake input.
      mkShenJit = pkgs: pkgs.stdenv.mkDerivation {
        pname = "shen-jit";
        version = shen-jit.shortRev or "dev";
        src = shen-jit;
        enableParallelBuilding = true;
        dontStrip = true; # the executable carries its image after the binary
        dontFixup = true;
        installPhase = ''
          mkdir -p $out/bin $out/share/shen-jit
          cp -R . $out/share/shen-jit/
          ln -s $out/share/shen-jit/build/shen-jit $out/bin/shen-jit
        '';
      };
    in {
      packages = each (system: pkgs: rec {
        shen-jit-host = mkShenJit pkgs;
        yggdrasil = (pkgs.buildGoModule.override { go = pkgs.go_1_27; }) {
          pname = "yggdrasil";
          version = self.shortRev or self.dirtyShortRev or "dev";
          src = pkgs.lib.cleanSource ./.;
          vendorHash = null;
          subPackages = [ "." ];
          doCheck = false; # tests need a stage-1 Shen host; see checks
        };
        default = yggdrasil;
      });

      apps = each (system: pkgs: {
        default = {
          type = "app";
          program = "${self.packages.${system}.yggdrasil}/bin/yggdrasil";
        };
      });

      checks = each (system: pkgs: {
        inherit (self.packages.${system}) yggdrasil;
        shake-fib = pkgs.runCommand "yggdrasil-shake-fib" {
          nativeBuildInputs = [
            self.packages.${system}.yggdrasil
            self.packages.${system}.shen-jit-host
          ];
        } ''
          export HOME=$TMPDIR
          export YGGDRASIL_HOST=${self.packages.${system}.shen-jit-host}/bin/shen-jit
          cp ${./tests}/fib.shen . && chmod u+w fib.shen
          yggdrasil shake fib.shen $TMPDIR/out --kernel 43.7
          test -f $TMPDIR/out/kernel.kl
          test -f $TMPDIR/out/fib.kl
          test -f $TMPDIR/out/yggdrasil.manifest.txt
          touch $out
        '';
      });

      devShells = each (system: pkgs: {
        default = pkgs.mkShell {
          packages = tools pkgs ++ [
            self.packages.${system}.yggdrasil
            self.packages.${system}.shen-jit-host
          ];
          env = {
            GOTOOLCHAIN = "local";
            YGGDRASIL_HOST = "${self.packages.${system}.shen-jit-host}/bin/shen-jit";
            YGGDRASIL_SHEN_WASM_SRC = "${shen-wasm}";
            YGGDRASIL_SHEN_SCHEME_SRC = "${shen-scheme}";
          };
        };
      });
    };
}
