# ABOUTME: Packages native macOS notifications for the Mac and NS Emacs ports.
# ABOUTME: The Lisp loader looks for its dynamic module beside the loaded library.
{
  lib,
  stdenv,
  fetchFromGitHub,
  emacs,
  coreutils,
}:
stdenv.mkDerivation {
  pname = "macos-notifications";
  version = "0.1-unstable-2026-12-19";
  src = fetchFromGitHub {
    owner = "dakra";
    repo = "macos-notifications";
    rev = "fa71cf1850a6a6b0d63b5d4420a30b4c1583021a";
    hash = "sha256-VSlN6FFPrxm6/iKUz6ybefE83c027UpBnCJA9lupkhQ=";
  };

  patches = [ ./macos-notifications.patch ];
  makeFlags = [
    "EMACS=${emacs}/bin/emacs"
    "MODULE_SUFFIX=.dylib"
  ];

  installPhase = ''
    runHook preInstall
    install -Dm444 -t "$out/share/emacs/site-lisp" \
      macos-notifications.el{,c} macos-notifications-module.dylib
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    ${coreutils}/bin/timeout 30 ${emacs}/bin/emacs -Q --batch \
      -L "$out/share/emacs/site-lisp" -l ./macos-notifications-tests.el \
      -f ert-run-tests-batch-and-exit </dev/null
    runHook postInstallCheck
  '';

  passthru.packageRequires = [ ];
  meta = {
    description = "Native macOS notifications with click callbacks for Emacs";
    homepage = "https://github.com/dakra/macos-notifications";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.darwin;
  };
}
