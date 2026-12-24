# From: https://github.com/amusingimpala75/.dotfiles/blob/master/packages/emacs-packages/reader/package.nix
{
  fetchFromGitea,
  lib,
  melpaBuild,
  stdenv,
  emacs,
  pkg-config,
  mupdf-headless,
  ...
}:
let
  version = "0.4.1-unstable-2026-12-24";
  src = fetchFromGitea {
    domain = "codeberg.org";
    owner = "liaowang11";
    repo = "emacs-reader";
    rev = "5a529b683fa91336346ebb0b417b86e8160a5f5f";
    hash = "sha256-5Si0c9lqDK0jSb2HC90dl+QODyN/LDBkM1nD5NX2hi4=";
  };
  core = stdenv.mkDerivation {
    inherit src;
    name = "emureader-dyn";
    buildFlags = [ "CC=cc" ];
    nativeBuildInputs = [ pkg-config ];
    buildInputs = [
      mupdf-headless
      emacs
    ];
    installPhase = ''
      runHook preInstall

      install -Dm444 -t $out/lib/ emureader-dyn${stdenv.targetPlatform.extensions.sharedLibrary}

      runHook postInstall
    '';
    # Necessary on darwin (tries to use homebrew over nix for some reason)
    patches = [ ./0001-remove-pkg-config-disabling-block-just-always-use-it.patch ];
  };
in
melpaBuild {
  pname = "emureader";
  inherit src version;
  files = ''(:defaults "${lib.getLib core}/lib/emureader-dyn.*")'';
}
