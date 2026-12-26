# ABOUTME: Gives a copied Emacs.app its own name, bundle identifier and environment in Info.plist.
# ABOUTME: Drops the handlers that would compete with the main Emacs.app for links, files and Services entries.
import json
import plistlib
import sys

plist_path, name, identifier, environment_path = sys.argv[1:5]

with open(plist_path, "rb") as handle:
    plist = plistlib.load(handle)

plist["CFBundleName"] = plist["CFBundleDisplayName"] = name
plist["CFBundleIdentifier"] = identifier
plist.pop("CFBundleIconName", None)

plist.pop("CFBundleURLTypes", None)
plist.pop("NSServices", None)
for document_type in plist.get("CFBundleDocumentTypes", []):
    # Offered under "Open With", never picked as the default.
    document_type["LSHandlerRank"] = "Alternate"

with open(environment_path) as handle:
    environment = json.load(handle)
taken = environment.keys() & plist["LSEnvironment"].keys()
if taken:
    sys.exit("named-app: environment overrides package paths: " + ", ".join(sorted(taken)))
plist["LSEnvironment"].update(environment)

with open(plist_path, "wb") as handle:
    plistlib.dump(plist, handle)
