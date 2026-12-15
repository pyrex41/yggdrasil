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

      versions = builtins.fromJSON (builtins.readFile ./versions.json);

      # The ShenOSKernel releases in versions.json, fetched by their archive
      # SHA-256 (the same hash scripts/sync-kernel.sh checks) and unpacked.
      # Nothing under KLambda/<version>/ is vendored in git.
      kernelSrc = pkgs: version: k: pkgs.runCommand "ShenOSKernel-${version}" {
        src = pkgs.fetchurl {
          url = "https://github.com/Shen-Language/shen-sources/releases/download/${k.tag}/ShenOSKernel-${version}.tar.gz";
          sha256 = k.sha256;
        };
      } ''
        mkdir -p $out
        tar -xzf $src -C $out --strip-components=1
      '';
      kernelArgs = pkgs: nixpkgs.lib.concatStringsSep " "
        (nixpkgs.lib.mapAttrsToList (v: k: "${v}=${kernelSrc pkgs v k}") versions.kernels);
      syncKernel = pkgs: "PATH=${pkgs.jq}/bin:$PATH sh scripts/sync-kernel.sh ${kernelArgs pkgs}";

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

      # A git checkout needs the kernel and an earlier Shen/JIT to build stage 0.
      # These are the same platform-specific archives pinned by tools/ci-deps.sh.
      mkShenJit = pkgs: pkgs.stdenv.mkDerivation {
        pname = "shen-jit";
        version = shen-jit.shortRev or "dev";
        src = shen-jit;
        bootstrap = pkgs.fetchurl (let
          archives = {
            aarch64-darwin = { suffix = "macos-arm64"; hash = "4c21b9e3b100dec8411ca5a1685fd7acb6afc79d8c304b930af6bde4c5a7fb91"; };
            aarch64-linux = { suffix = "linux-arm64-static"; hash = "2aad3cce35a39be0d9f8859122a4ad1582564ba6afad597054b2cfb2011f0f9d"; };
            x86_64-linux = { suffix = "linux-x86_64-static"; hash = "4e569fe92e24a722afe406807e7ad3271fd2d6cc4b7744c981536f732e2953bd"; };
          };
          archive = archives.${pkgs.stdenv.hostPlatform.system};
        in {
          url = "https://github.com/tizoc/shen-jit/releases/download/v0.1/shen-jit-0.1-${archive.suffix}.tar.gz";
          sha256 = archive.hash;
        });
        kernel = kernelSrc pkgs "43.7" versions.kernels."43.7";
        enableParallelBuilding = true;
        preBuild = ''
          mkdir -p .deps/shen-jit .deps/kernel
          tar -xzf "$bootstrap" -C .deps/shen-jit --strip-components=1
          cp -R "$kernel"/. .deps/kernel/
        '';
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
          vendorHash = "sha256-Gn9g9YYJCVbtXU5c5JFHNCC9MIObk0cr5fcq9maw8PU=";
          subPackages = [ "." ];
          preBuild = syncKernel pkgs;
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
          # go:embed needs KLambda/<version>/ in the working tree (copies, not
          # symlinks); this is a no-op once the pinned kernel is in place.
          shellHook = ''
            ${syncKernel pkgs}
          '';
        };
      });
    };
}
