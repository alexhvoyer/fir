#!/bin/sh
# Syncs the string catalogs from the last simulator build, then fails if any string lacks a translation:
# ./scripts/check-strings.sh [derived data folder]. New keys arrive untranslated, so they show here.
set -eu
cd "$(dirname "$0")/.."

./scripts/sync-strings.sh "$@"

python3 -I - Fir/Localizable.xcstrings Fir/InfoPlist.xcstrings FirShare/Localizable.xcstrings \
    FirWidget/Localizable.xcstrings <<'EOF'
import json, sys

missing = 0
for path in sys.argv[1:]:
    strings = json.load(open(path))["strings"]
    languages = {lang for entry in strings.values() for lang in entry.get("localizations", {})} - {"en"}
    for key, entry in strings.items():
        # Stale keys are gone from the code; Xcode drops them on its next sync.
        if entry.get("shouldTranslate") is False or entry.get("extractionState") == "stale":
            continue
        done = {lang for lang, loc in entry.get("localizations", {}).items()
                if loc.get("stringUnit", {}).get("state") == "translated" or "variations" in loc}
        if languages - done:
            missing += 1
            print(f"{path}: {key!r} needs {', '.join(sorted(languages - done))}", file=sys.stderr)
if missing:
    sys.exit(f"{missing} strings need translations.")
print("Every string is translated.")
EOF
