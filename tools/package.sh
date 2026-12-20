#!/bin/bash
# Baut dist/CouchContest-<version>.zip: darin der Ordner CouchContest/ zum Entpacken nach <ReSkate>/Mods/.
# Prüft vorher alle Module (luac) und die Simulation.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PKG="$ROOT/mod/CouchContest"
VERSION="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['version_number'])" "$PKG/manifest.json")"
find "$PKG/plugin" -name "*.lua" -exec luac -p {} +
(cd "$ROOT" && lua test/sim.lua > /dev/null) || { echo "Simulation fehlgeschlagen"; exit 1; }
cp "$ROOT/README.md" "$ROOT/CHANGELOG.md" "$ROOT/LICENSE" "$PKG/"
mkdir -p "$ROOT/dist"
OUT="$ROOT/dist/CouchContest-$VERSION.zip"
rm -f "$OUT"
# ohne zip-Programm: Python
python3 - "$ROOT/mod" "$OUT" <<'PY'
import os, sys, zipfile
base, out = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for d, _, files in os.walk(os.path.join(base, "CouchContest")):
        for f in sorted(files):
            if f == ".DS_Store": continue
            p = os.path.join(d, f)
            z.write(p, os.path.relpath(p, base))
PY
echo "$OUT"
