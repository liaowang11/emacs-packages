# ABOUTME: Ensures the standalone flake keeps the pinned Emacs package customizations and Darwin client app script.
# ABOUTME: Guards the moved packaging logic now that the main repo consumes this flake as an input.
{ lib }:
let
  flakeText = builtins.readFile ../flake.nix;
  createEmacsClientApp = builtins.readFile ../create-emacs-client-app.sh;
  emureaderPackage = builtins.readFile ../packages/emacs/emureader.nix;
  peleNativePackage = builtins.readFile ../packages/emacs/pele-native.nix;

  assertHas =
    needle: text:
    lib.asserts.assertMsg (lib.hasInfix needle text) ''
      Expected to find:
        ${needle}
    '';

  assertLacks =
    needle: text:
    lib.asserts.assertMsg (!lib.hasInfix needle text) ''
      Expected not to find:
        ${needle}
    '';

  checks = [
    (assertHas ''"aarch64-linux"'' flakeText)
    (assertHas "tramp-rpc.url = \"github:liaowang11/emacs-tramp-rpc\";" flakeText)
    (assertLacks "github:ArthurHeymans/emacs-tramp-rpc" flakeText)
    (assertHas "tramp-rpc.overlays.default" flakeText)
    (assertHas "epkgs.tramp-rpc" flakeText)
    (assertHas "tramp-rpc-server = tramp-rpc.packages.\${system}.tramp-rpc-server;" flakeText)
    (assertHas "telegaPackage = epkgs.melpaPackages.telega.overrideAttrs" flakeText)
    (assertHas "emureader = epkgs.callPackage ./packages/emacs/emureader.nix { };" flakeText)
    (assertHas "pele-src = {" flakeText)
    (assertHas "url = \"github:LuciusChen/pele.el\";" flakeText)
    (assertHas "peleNative = epkgs.callPackage ./packages/emacs/pele-native.nix { inherit pele-src; };" flakeText)
    (assertLacks "lib.optionals gui [ peleNative ]" flakeText)
    (assertHas "peleNative" flakeText)
    (assertHas "TEXT_BACKEND=" peleNativePackage)
    (assertHas "owner = \"liaowang11\";" emureaderPackage)
    (assertHas "pname = \"emureader\";" emureaderPackage)
    (assertHas "emureader-dyn" emureaderPackage)
    (assertLacks "owner = \"MonadicSheep\";" emureaderPackage)
    (assertHas "telega-src = {" flakeText)
    (assertLacks "url = \"github:liaowang11/telega.el\";" flakeText)
    (assertLacks "url = \"github:liaowang11/telega.el?ref=wip/forum-topic-commands\";" flakeText)
    (assertHas "flake = false;" flakeText)
    (assertHas "src = telega-src;" flakeText)
    (assertLacks "version = \"0.8.602\";" flakeText)
    (assertLacks "version = \"1.8.61-11e254af6\"" flakeText)
    (assertLacks "rev = \"11e254af6\"" flakeText)
    (assertLacks "tdlibCompatible = pkgs.tdlib;" flakeText)
    (assertLacks "buildInputs = (lib.remove pkgs.tdlib old.buildInputs) ++ [ tdlibCompatible ];" flakeText)
    (assertLacks "substituteInPlace td/telegram/StarManager.cpp" flakeText)
    (assertHas "substituteInPlace telega-ffplay.el" flakeText)
    (assertHas "executable-find \"ffplay\"" flakeText)
    (assertHas "executable-find \"ffmpeg\"" flakeText)
    (assertHas "ffprobe -v error " flakeText)
    (assertLacks "pkgs.stdenv.isDarwin" flakeText)
    (assertHas "pkgs.stdenv.hostPlatform.isDarwin" flakeText)
    (assertHas "basePkgs.emacs-macport.override" flakeText)
    (assertLacks "pkgs.emacs-macport.override" flakeText)
    (assertHas "Add :CFBundleName string Emacs" flakeText)
    (assertHas "Add :CFBundleDisplayName string Emacs" flakeText)
    (assertHas "/usr/bin/osacompile" createEmacsClientApp)
    (assertHas "Emacs Client.app" createEmacsClientApp)
    (assertHas "org-protocol" createEmacsClientApp)
    (assertHas ''emacsClientPath & " -c -n "'' createEmacsClientApp)
    (assertLacks " -c -a '' -n" createEmacsClientApp)
    (assertLacks ''do shell script "open '' createEmacsClientApp)
  ];
in
builtins.foldl' (acc: check: builtins.seq acc check) true checks
