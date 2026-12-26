# ABOUTME: Copies a built Emacs.app under another name and identity, so two Emacs versions can be installed together.
# ABOUTME: Puts emacsclient in the bundle and lets the consumer add LSEnvironment entries.
{
  lib,
  runCommand,
  python3,
  emacsPackage,
  appName,
  bundleIdentifier,
  icon,
  # Extra LSEnvironment entries. LaunchServices does not expand `~` or `$HOME`.
  environment ? { },
}:
runCommand "emacs-named-app-${emacsPackage.emacs.version}"
  {
    environmentJson = builtins.toJSON environment;
    passAsFile = [ "environmentJson" ];
    passthru = { inherit emacsPackage appName bundleIdentifier; };
  }
  ''
    app="$out/Applications/${appName}.app"
    mkdir -p "$out/Applications"
    cp -R ${emacsPackage}/Applications/Emacs.app "$app"
    chmod -R u+w "$app"

    # Packages such as with-editor look for a matching emacsclient in `bin`
    # next to the executable. The one on PATH belongs to the other version.
    mkdir "$app/Contents/MacOS/bin"
    cp ${emacsPackage.emacs}/bin/emacsclient "$app/Contents/MacOS/bin/emacsclient"

    # Without the asset catalog macOS draws the .icns, which tells the two
    # apps apart in the Dock.
    rm -f "$app/Contents/Resources/Assets.car"
    cp ${icon} "$app/Contents/Resources/Emacs.icns"

    ${python3}/bin/python3 ${./named-app.py} \
      "$app/Contents/Info.plist" ${lib.escapeShellArg appName} \
      ${bundleIdentifier} "$environmentJsonPath"
  ''
