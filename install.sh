#!/bin/bash
# Kopiert das Plugin in den ReSkate-Mods-Ordner (vorhandene Version wird ersetzt).
# ReSkate lädt geänderte Plugin-Dateien im laufenden Spiel neu.
set -euo pipefail
SRC="$(cd "$(dirname "$0")" && pwd)/mod/CouchContest"
DEST="${RESKATE_DIR:-/mnt/Games2TB/ReSkate}/Mods/CouchContest"
find "$SRC/plugin" -name "*.lua" -exec luac -p {} +
mkdir -p "$DEST"
rsync -a --delete "$SRC/" "$DEST/"
echo "Installiert nach $DEST"
