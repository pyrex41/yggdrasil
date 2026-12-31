{
  description = "Yggdrasil — Shen tree-shaker (Shen -> portable KLambda) with 3 stage-1 hosts";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    shen-wasm = {
      url = "github:pyrex41/shen-wasm";
      flake = false;
    };
    shen-scheme = {
      url = "github:tizoc/shen-scheme";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, shen-wasm, shen-scheme }:
    let
      systems = [ "aarch64-darwin" "aarch64-linux" "x86_64-linux" ];
      each = f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});

      versions = builtins.fromJSON (builtins.readFile ./versions.json);

      # The ShenOSKernel releases in versions.json, fetched by their archive
      # SHA-256 (the same hash scripts/sync-kernel.sh checks) and unpacked.
      # Refresh the module snapshot from the pinned archive during packaging.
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

      # Use the published source archive and its compiler seed, as in CI.
      # These are the same platform-specific archives pinned by tools/ci-deps.sh.
      mkShenJit = pkgs: pkgs.stdenv.mkDerivation {
        pname = "shen-jit";
        version = "0.24";
        src = pkgs.fetchurl {
          url = "https://github.com/tizoc/shen-jit/releases/download/v0.24/shen-jit-0.24.tar.gz";
          sha256 = versions.hosts.shen-jit.releases."0.24".sha256;
        };
        bootstrap = pkgs.fetchurl (let
          archives = {
            aarch64-darwin = { suffix = "macos-arm64"; hash = "56c33d304b8b105a43663a8c1a6b2df69178b974c78989ac2d2b84bf358f8b81"; };
            aarch64-linux = { suffix = "linux-arm64-static"; hash = "1fd93b16b98b29df3e5da2a11958d0c705df21905142dc10fb5e92c81434c201"; };
            x86_64-linux = { suffix = "linux-x86_64-static"; hash = "33636d9c3bbf3033a12a2b90e74a437fc1632bc160fe7bd50d360b7ec91c209a"; };
          };
          archive = archives.${pkgs.stdenv.hostPlatform.system};
        in {
          url = "https://github.com/tizoc/shen-jit/releases/download/v0.21/shen-jit-0.21-${archive.suffix}.tar.gz";
          sha256 = archive.hash;
        });
        kernel = kernelSrc pkgs versions.default_kernel versions.kernels.${versions.default_kernel};
        enableParallelBuilding = true;
        preBuild = ''
          ${pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isDarwin "export PATH=$PATH:/usr/bin"}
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
          yggdrasil shake fib.shen $TMPDIR/out --kernel ${versions.default_kernel}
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
