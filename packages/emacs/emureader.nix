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
  version = "0.4.1-unstable-2026-12-27";
  src = fetchFromGitea {
    domain = "codeberg.org";
    owner = "liaowang11";
    repo = "emacs-reader";
    rev = "df2ef381b1401c648ef0d98d5414a4d048c5f848";
    hash = "sha256-uF+RXSjau6iMuyoz0/xwo3Qtrml1qaePw2+NB7vnxko=";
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
