# ABOUTME: Checks that the second Emacs app has its own identity, client and environment.
# ABOUTME: Guards against it taking links, files or Services entries from the main Emacs.app.
import pathlib
import plistlib
import re
import subprocess
import sys

app = pathlib.Path(sys.argv[1])
with open(app / "Contents/Info.plist", "rb") as handle:
    plist = plistlib.load(handle)

assert plist["CFBundleIdentifier"] == "org.gnu.Emacs32"
assert plist["CFBundleName"] == plist["CFBundleDisplayName"] == app.stem == "Emacs 32"
assert "CFBundleURLTypes" not in plist
assert "NSServices" not in plist
ranks = {entry.get("LSHandlerRank") for entry in plist["CFBundleDocumentTypes"]}
assert ranks == {"Alternate"}, ranks

environment = plist["LSEnvironment"]
assert environment["EMACS_SERVER_NAME"] == "emacs32"
assert pathlib.Path(environment["EMACSLOADPATH"].split(":")[0]).is_dir()

client = app / "Contents/MacOS/bin/emacsclient"
assert client.is_file() and not client.is_symlink()
version = subprocess.run([client, "--version"], capture_output=True, text=True, check=True).stdout
assert re.search(r"\b32\.", version), version
