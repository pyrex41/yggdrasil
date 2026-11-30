{
  description = "Yggdrasil — complete Nix toolchain for Shen shaking and stage-2 targets";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  outputs = { self, nixpkgs }:
    let
      systems = [ "aarch64-darwin" "aarch64-linux" "x86_64-linux" ];
      each = f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});
      # The one table of supported kernels, hosts and target releases.  The CLI
      # reads the same file; nothing about a version is written twice.
      versions = builtins.fromJSON (builtins.readFile ./versions.json);
      attr = builtins.replaceStrings [ "." ] [ "_" ];
      # A builders.json target's port repository, for the targets whose checkout
      # a build only reads.  The others write into it, so a store path cannot
      # serve them; they use sibling checkouts (docs/versions.md).
      readOnlyPorts = {
        go = { repo = "shen-go"; env = "YGGDRASIL_SHEN_GO_DIR"; tools = pkgs: [ pkgs.go_1_27 ]; };
        lua = { repo = "shen-lua"; env = "YGGDRASIL_SHEN_LUA_DIR"; tools = pkgs: [ pkgs.luajit ]; };
      };
      tools = pkgs: with pkgs; [
        go_1_27 git gnumake clang cmake ninja pkg-config
        sbcl clisp ecl luajit luarocks rustc cargo nodejs_22 julia chez swift
        beamPackages.erlang maven graalvmPackages.graalvm-ce
        python3 curl unzip gnutar coreutils
      ] ++ lib.optionals stdenv.hostPlatform.isLinux [ gcc gforth ];

      # A Shen/JIT release from its source tarball, which builds with a C
      # compiler alone.  $out/share/shen-jit is the tree the jit target reads.
      shenJit = pkgs: version: release: pkgs.stdenv.mkDerivation {
        pname = "shen-jit";
        inherit version;
        src = pkgs.fetchurl {
          url = "https://github.com/tizoc/shen-jit/releases/download/v${version}/shen-jit-${version}.tar.gz";
          inherit (release) sha256;
        };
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
      packages = each (system: pkgs:
        let
          hosts = pkgs.lib.mapAttrs' (version: release:
            pkgs.lib.nameValuePair "shen-jit-${attr version}" (shenJit pkgs version release))
            versions.hosts.shen-jit;
        in hosts // rec {
          yggdrasil = (pkgs.buildGoModule.override { go = pkgs.go_1_27; }) {
            pname = "yggdrasil";
            version = self.shortRev or self.dirtyShortRev or "dev";
            src = pkgs.lib.cleanSource ./.;
            vendorHash = null;
            subPackages = [ "." ];
            doCheck = false; # the tests need Shen hosts; see checks
            # The builders are embedded and run as they are; the Linux sandbox
            # has no /usr/bin/env.
            postPatch = "patchShebangs builders";
          };
          toolchain = pkgs.buildEnv { name = "yggdrasil-toolchain"; paths = tools pkgs; };
          default = yggdrasil;
        });

      apps = each (system: pkgs: { default = { type = "app"; program = "${self.packages.${system}.yggdrasil}/bin/yggdrasil"; }; });

      # `nix flake check`: every host in the table shakes fib, builds it for the
      # jit target and compares the output with the golden.
      checks = each (system: pkgs:
        pkgs.lib.mapAttrs' (version: release:
          let host = self.packages.${system}."shen-jit-${attr version}";
          in pkgs.lib.nameValuePair "jit-${attr version}"
            (pkgs.runCommandCC "yggdrasil-jit-${version}"
              { nativeBuildInputs = [ self.packages.${system}.yggdrasil pkgs.gnumake ]; } ''
              export HOME=$TMPDIR
              export YGGDRASIL_HOST=${host}/bin/shen-jit
              export YGGDRASIL_SHEN_JIT_DIR=${host}/share/shen-jit
              # The shake writes fib.kl beside the source, so it needs a copy.
              cp ${./tests}/fib.shen ${./tests}/fib.expected . && chmod u+w fib.*
              yggdrasil run fib.shen $TMPDIR/out --target jit --kernel ${release.kernel} > got
              diff got fib.expected
              touch $out
            ''))
          versions.hosts.shen-jit
        // { inherit (self.packages.${system}) yggdrasil; });

      # `nix develop .#set-43_4`: the CLI, that kernel's host, and the pinned
      # releases of the read-only targets.
      devShells = each (system: pkgs:
        let
          setShell = kernel: set:
            let
              version = set.host.shen-jit;
              host = self.packages.${system}."shen-jit-${attr version}";
              pinned = pkgs.lib.filterAttrs (t: row: readOnlyPorts ? ${t} && row ? hash) set.targets;
              portEnv = pkgs.lib.mapAttrs' (t: row: pkgs.lib.nameValuePair readOnlyPorts.${t}.env
                "${pkgs.fetchFromGitHub {
                  owner = "pyrex41";
                  inherit (readOnlyPorts.${t}) repo;
                  inherit (row) rev hash;
                }}") pinned;
            in pkgs.mkShell {
              packages = [ self.packages.${system}.yggdrasil host pkgs.gnumake ]
                ++ pkgs.lib.concatMap (t: readOnlyPorts.${t}.tools pkgs) (builtins.attrNames pinned);
              env = portEnv // {
                GOTOOLCHAIN = "local";
                YGGDRASIL_HOST = "${host}/bin/shen-jit";
                YGGDRASIL_SHEN_JIT_DIR = "${host}/share/shen-jit";
              };
            };
        in pkgs.lib.mapAttrs' (kernel: set: pkgs.lib.nameValuePair "set-${attr kernel}" (setShell kernel set)) versions.sets
        // {
          default = pkgs.mkShell { packages = tools pkgs; env.GOTOOLCHAIN = "local"; JAVA_HOME = "${pkgs.graalvmPackages.graalvm-ce}"; };
        });
    };
}
