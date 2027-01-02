{
  description = "Standalone Emacs final-package builds";

  nixConfig = {
    extra-substituters = [ "https://iosevka-wliao.cachix.org" ];
    extra-trusted-public-keys = [
      "iosevka-wliao.cachix.org-1:IJ+8jBJgx0SkMs2IA7V7XME5tdcVmpQSoL2JH1Bcy9E="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    emacs-overlay = {
      url = "github:nix-community/emacs-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    tramp-rpc.url = "github:liaowang11/emacs-tramp-rpc";
    diffbandit-src = {
      url = "github:liaowang11/diffbandit.el";
      flake = false;
    };
    telega-src = {
      url = "github:liaowang11/telega.el/master";
      flake = false;
    };
    emacs-mac-src = {
      url = "github:liaowang11/emacs-mac?ref=emacs-mac-31";
      flake = false;
    };
    emacs-mac-32-src = {
      url = "github:liaowang11/emacs-mac?ref=emacs-mac-32";
      flake = false;
    };
    pele-src = {
      url = "github:LuciusChen/pele.el";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      emacs-overlay,
      tramp-rpc,
      diffbandit-src,
      telega-src,
      emacs-mac-src,
      emacs-mac-32-src,
      pele-src,
    }:
    let
      lib = nixpkgs.lib;
      supportedSystems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAllSystems = lib.genAttrs supportedSystems;

      mkPkgs =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
          overlays = [
            emacs-overlay.overlay
            tramp-rpc.overlays.default
          ];
        };
      mkBasePkgs =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };

      createEmacsClientApp = ./create-emacs-client-app.sh;

      mkBasePackages =
        pkgs: basePkgs:
        let
          # macOS Tahoe "liquid glass" icon (github.com/leaferiksen/emacs-liquid-glass-icon).
          # The .icns is the pre-Tahoe fallback; Assets.car holds the liquid-glass
          # asset catalog, activated by pointing CFBundleIconName at it.
          liquidGlassIcns = ./patches/liquid-glass/Emacs.icns;
          liquidGlassAssets = ./patches/liquid-glass/Assets.car;
          installIcon = ''
            resources="$out/Applications/Emacs.app/Contents/Resources"
            plist="$out/Applications/Emacs.app/Contents/Info.plist"
            cp ${liquidGlassIcns} "$resources/Emacs.icns"
            cp ${liquidGlassAssets} "$resources/Assets.car"
            ${pkgs.xcbuild}/bin/PlistBuddy -c 'Add :CFBundleName string Emacs' "$plist" 2>/dev/null \
              || ${pkgs.xcbuild}/bin/PlistBuddy -c 'Set :CFBundleName Emacs' "$plist"
            ${pkgs.xcbuild}/bin/PlistBuddy -c 'Add :CFBundleDisplayName string Emacs' "$plist" 2>/dev/null \
              || ${pkgs.xcbuild}/bin/PlistBuddy -c 'Set :CFBundleDisplayName Emacs' "$plist"
            ${pkgs.xcbuild}/bin/PlistBuddy -c 'Delete :CFBundleIconName' "$plist"
            ${pkgs.xcbuild}/bin/PlistBuddy -c 'Add :CFBundleIconName string Emacs' "$plist"
          '';
          # The CoreText fontmap fix is already present in current nixpkgs pango,
          # so keep librsvg on the stock dependency instead of reapplying the patch.
          mkLibrsvg = packageSet: packageSet.librsvg;
          emacsPlus =
            (pkgs.emacs.override {
              librsvg = mkLibrsvg pkgs;
            }).overrideAttrs
              (old: {
                separateDebugInfo = true;
                passthru = (old.passthru or { }) // {
                  treeSitter = true;
                };
                # fix-window-role and fix-macos-tahoe-scrolling both landed
                # in upstream Emacs 31.1 (the latter as emacs-mirror/emacs@046f5ef0),
                # so emacs-plus dropped both from its emacs-31 patch set too.
                patches = (old.patches or [ ]) ++ [
                  ./patches/system-appearance.patch
                  ./patches/round-undecorated-frame.patch
                  ./patches/mac-font-use-typo-metrics.patch
                  ./patches/fix-ns-x-colors.patch
                  ./patches/fix-ns-scroll-crash.patch
                ];
                postInstall = (old.postInstall or "") + installIcon;
              });
          mkEmacsMac =
            {
              src,
              version,
              obsoletePatches ? [ ],
            }:
            (basePkgs.emacs-macport.override {
              librsvg = mkLibrsvg basePkgs;
            }).overrideAttrs
              (old: {
                # nixpkgs still packages the 30.x mac port, so the version and
                # the patch set both need adjusting for the newer sources.
                inherit src version;
                # Emacs 31.1 carries these nixpkgs backports upstream, so the
                # patches no longer apply and patchPhase fails on them.
                patches = builtins.filter (
                  patch:
                  !(lib.any (obsolete: lib.hasInfix obsolete (builtins.baseNameOf (toString patch))) (
                    [
                      "treesit-0.26"
                      "ts-query-pred"
                      "risky-intern-calls-80574"
                      "CVE-2026-79992"
                    ]
                    ++ obsoletePatches
                  ))
                ) (old.patches or [ ]);
                configureFlags = old.configureFlags ++ [ "--with-xwidgets" ];
                env = (old.env or { }) // {
                  # Emacs sizes its fd budget (and rlimit) from FD_SETSIZE;
                  # the Darwin default of 1024 starves LSP file watchers on
                  # large projects. Same value as the homebrew emacs-mac
                  # formula's --with-unlimited-select option.
                  NIX_CFLAGS_COMPILE = (old.env.NIX_CFLAGS_COMPILE or "") + " -DFD_SETSIZE=10000";
                };
                postInstall = (old.postInstall or "") + installIcon;
              });
          emacsMac = mkEmacsMac {
            src = emacs-mac-src;
            version = "31.1";
          };
          emacsMac32 = mkEmacsMac {
            src = emacs-mac-32-src;
            version = "32.0.50";
            obsoletePatches = [
              "CVE-2024-53920"
              "CVE-2026-108976"
              "tramp-get-connection-local-criteria-30"
            ];
          };
        in
        {
          inherit emacsMac emacsMac32 emacsPlus;
        };

      mkExtraPackages =
        pkgs: epkgs:
        let
          telegaPackage = epkgs.melpaPackages.telega.overrideAttrs (old: {
            src = telega-src;
            postPatch = (old.postPatch or "") + ''
              substituteInPlace telega-ffplay.el --replace '"ffmpeg -v quiet ' '"${pkgs.ffmpeg}/bin/ffmpeg -v quiet '
              substituteInPlace telega-ffplay.el --replace '(executable-find "ffplay")' '"${pkgs.ffmpeg}/bin/ffplay"'
              substituteInPlace telega-ffplay.el --replace '(executable-find "ffmpeg")' '"${pkgs.ffmpeg}/bin/ffmpeg"'
              substituteInPlace telega-ffplay.el --replace '"ffprobe -v error ' '"${pkgs.ffmpeg}/bin/ffprobe -v error '
              substituteInPlace telega-ffplay.el --replace '"ffmpeg -v 0 -i ' '"${pkgs.ffmpeg}/bin/ffmpeg -v 0 -i '
            '';
          });
          emureader = epkgs.callPackage ./packages/emacs/emureader.nix { };
          peleNative = epkgs.callPackage ./packages/emacs/pele-native.nix { inherit pele-src; };
        in
        [
          epkgs.mu4e
          epkgs.tramp-rpc
          (epkgs.callPackage "${diffbandit-src}/package.nix" { })
          telegaPackage
        ]
        ++ [
          emureader
          peleNative
        ]
        ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
          (epkgs.callPackage ./packages/emacs/macos-notifications.nix { })
        ]
        ++ (with epkgs.melpaPackages; [
          vterm
          jinx
        ])
        ++ (with epkgs.manualPackages; [
          treesit-grammars.with-all-grammars
        ]);

      mkFinalPackage =
        system:
        {
          plus ? false,
          mac32 ? false,
          gui ? true,
        }:
        let
          pkgs = mkPkgs system;
          basePkgs = mkBasePkgs system;
          basePackages = mkBasePackages pkgs basePkgs;
          emacsPackage =
            if pkgs.stdenv.hostPlatform.isDarwin then
              if plus then
                basePackages.emacsPlus
              else if mac32 then
                basePackages.emacsMac32
              else
                basePackages.emacsMac
            else if gui then
              pkgs.emacs-pgtk
            else
              pkgs.emacs-nox;
          epkgs = pkgs.emacsPackagesFor emacsPackage;
          withPackages = epkgs.emacsWithPackages (mkExtraPackages pkgs);
          # The stock wrapper app only works when the shell wrapper exports the
          # package paths, which a macOS login restore never does.
          macBundle = pkgs.callPackage ./packages/emacs/mac-bundle.nix { };
        in
        if pkgs.stdenv.hostPlatform.isDarwin then macBundle withPackages else withPackages;

      mkClientApp =
        pkgs: emacsFinalPackage:
        pkgs.stdenvNoCC.mkDerivation {
          pname = "emacs-client-app";
          version = emacsFinalPackage.emacs.version;
          dontUnpack = true;
          installPhase = ''
            mkdir -p "$out/Applications"
            ${pkgs.runtimeShell} ${createEmacsClientApp} \
              "$out/Applications" \
              "${emacsFinalPackage}/Applications/Emacs.app" \
              "${emacsFinalPackage}/bin/emacsclient"
          '';
          meta = {
            platforms = lib.platforms.darwin;
          };
        };

      mkPackages =
        system:
        let
          pkgs = mkPkgs system;
        in
        {
          tramp-rpc-server = tramp-rpc.packages.${system}.tramp-rpc-server;
        }
        // (
          if pkgs.stdenv.hostPlatform.isDarwin then
            let
              defaultPackage = mkFinalPackage system { };
              plusPackage = mkFinalPackage system { plus = true; };
              mac32Package = mkFinalPackage system { mac32 = true; };
            in
            {
              default = defaultPackage;
              macport = defaultPackage;
              plus = plusPackage;
              macport-32 = mac32Package;
              # Installs next to the default Emacs.app. Consumers add their own
              # environment with `.override { environment = { ... }; }`.
              macport-32-app = pkgs.callPackage ./packages/emacs/named-app.nix {
                emacsPackage = mac32Package;
                appName = "Emacs 32";
                bundleIdentifier = "org.gnu.Emacs32";
                icon = "${emacs-mac-32-src}/mac/Emacs.app/Contents/Resources/Emacs.icns";
              };
              mu = pkgs.mu;
              client-app = mkClientApp pkgs defaultPackage;
              plus-client-app = mkClientApp pkgs plusPackage;
            }
          else
            {
              default = mkFinalPackage system { };
              gui = mkFinalPackage system { };
              tty = mkFinalPackage system {
                gui = false;
              };
              mu = pkgs.mu;
            }
        );
    in
    {
      packages = forAllSystems mkPackages;

      checks = forAllSystems (
        system:
        let
          pkgs = mkPkgs system;
          packages = self.packages.${system};
        in
        {
          default =
            assert lib.hasInfix "with-packages" packages.default.name;
            assert lib.any (pkg: (pkg.pname or null) == "tramp-rpc") packages.default.explicitRequires;
            assert lib.any (pkg: (pkg.pname or null) == "pele-native") packages.default.explicitRequires;
            pkgs.runCommand "emacs-final-package-check" { } "touch $out";
          tramp-rpc-server =
            assert packages.tramp-rpc-server.pname == "emacs-tramp-rpc";
            pkgs.runCommand "emacs-tramp-rpc-server-check" { } "touch $out";
          variants =
            assert (
              if pkgs.stdenv.hostPlatform.isDarwin then
                packages.default.drvPath != packages.plus.drvPath
              else
                packages.default.drvPath != packages.tty.drvPath
                && lib.any (pkg: (pkg.pname or null) == "pele-native") packages.tty.explicitRequires
            );
            pkgs.runCommand "emacs-final-package-variant-check" { } "touch $out";
          client-app =
            assert (
              if pkgs.stdenv.hostPlatform.isDarwin then
                let
                  defaultEmacsAppPath = builtins.unsafeDiscardStringContext "${packages.default}/Applications/Emacs.app";
                  defaultEmacsClientPath = builtins.unsafeDiscardStringContext "${packages.default}/bin/emacsclient";
                  plusEmacsAppPath = builtins.unsafeDiscardStringContext "${packages.plus}/Applications/Emacs.app";
                  plusEmacsClientPath = builtins.unsafeDiscardStringContext "${packages.plus}/bin/emacsclient";
                in
                packages."client-app".pname == "emacs-client-app"
                && packages."plus-client-app".pname == "emacs-client-app"
                && lib.hasInfix defaultEmacsAppPath packages."client-app".installPhase
                && lib.hasInfix defaultEmacsClientPath packages."client-app".installPhase
                && lib.hasInfix plusEmacsAppPath packages."plus-client-app".installPhase
                && lib.hasInfix plusEmacsClientPath packages."plus-client-app".installPhase
              else
                true
            );
            pkgs.runCommand "emacs-client-app-check" { } "touch $out";
          package-definitions =
            assert import ./tests/package-definitions.nix { inherit lib; };
            pkgs.runCommand "emacs-package-definitions-check" { } "touch $out";
          mu =
            let
              epkgs = pkgs.emacsPackagesFor pkgs.emacs;
            in
            assert packages.mu.version == epkgs.mu4e.version;
            pkgs.runCommand "emacs-mu-version-check" { } "touch $out";
          update-workflow =
            assert import ./tests/update-workflow.nix;
            pkgs.runCommand "emacs-update-workflow-check" { } "touch $out";
          mac-bundle =
            assert import ./tests/mac-bundle.nix { inherit lib; };
            pkgs.runCommand "emacs-mac-bundle-check" { } "touch $out";
        }
        // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
          macos-notifications =
            let
              notifications =
                package:
                lib.findFirst (
                  pkg: (pkg.pname or null) == "macos-notifications"
                ) (throw "Missing macos-notifications in ${package.name}") package.explicitRequires;
            in
            builtins.seq (notifications packages.plus) (notifications packages.default);
          # Starts the built Emacs.app from a copy outside the store, the way
          # Home Manager and a macOS login restore do.
          darwin-bundle =
            pkgs.runCommand "emacs-darwin-bundle-check"
              {
                nativeBuildInputs = [
                  pkgs.file
                  pkgs.python3
                ];
              }
              ''
                bash ${./tests/darwin-bundle.sh} ${packages.default}
                touch $out
              '';
          darwin-bundle-32 =
            pkgs.runCommand "emacs-darwin-bundle-32-check"
              {
                nativeBuildInputs = [
                  pkgs.file
                  pkgs.python3
                ];
              }
              ''
                bash ${./tests/darwin-bundle.sh} ${packages.macport-32}
                touch $out
              '';
          named-app = pkgs.runCommand "emacs-named-app-check" { nativeBuildInputs = [ pkgs.python3 ]; } ''
            python3 ${./tests/named-app.py} \
              "${
                packages.macport-32-app.override {
                  environment.EMACS_SERVER_NAME = "emacs32";
                }
              }/Applications/Emacs 32.app"
            touch $out
          '';
        }
      );
    };
}
