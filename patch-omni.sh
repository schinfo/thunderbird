#!/usr/bin/env bash
# Spielt thunderbird-folderpane-total-count.patch in die omni.ja von Thunderbird ein.
# Aufruf:  ./patch-omni.sh [apply|restore] [Pfad/zur/omni.ja]
# Thunderbird muss beendet sein. Nach jedem Thunderbird-Update erneut ausführen.
set -euo pipefail

MODE="${1:-apply}"
OMNI="${2:-/usr/lib/thunderbird/omni.ja}"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCH_FILE="$DIR/thunderbird-folderpane-total-count.patch"
TARGET="chrome/messenger/content/messenger/about3Pane.js"
BACKUP="$OMNI.orig"

SUDO=""
[ -w "$(dirname "$OMNI")" ] || SUDO="sudo"

if pgrep -x thunderbird >/dev/null 2>&1; then
  echo "Bitte Thunderbird zuerst beenden." >&2
  exit 1
fi

if [ "$MODE" = "restore" ]; then
  [ -f "$BACKUP" ] || { echo "Kein Backup gefunden: $BACKUP" >&2; exit 1; }
  $SUDO cp "$BACKUP" "$OMNI"
  echo "Original wiederhergestellt."
  exit 0
fi

[ -f "$OMNI" ] || { echo "Nicht gefunden: $OMNI" >&2; exit 1; }
[ -f "$PATCH_FILE" ] || { echo "Patch fehlt: $PATCH_FILE" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

mkdir "$WORK/omni"
# unzip meldet bei omni.ja eine harmlose Warnung (Exit-Code 1)
(cd "$WORK/omni" && unzip -q "$OMNI") || [ $? -le 1 ]

if grep -q "_updateSmartFolderTotals" "$WORK/omni/$TARGET"; then
  echo "Patch ist bereits eingespielt."
  exit 0
fi

# Erst trocken testen, damit nichts halb geändert wird.
(cd "$WORK/omni" && patch --dry-run -p0 "$TARGET" < "$PATCH_FILE") \
  || { echo "Patch passt nicht auf diese Thunderbird-Version." >&2; exit 1; }
(cd "$WORK/omni" && patch -p0 "$TARGET" < "$PATCH_FILE")

[ -f "$BACKUP" ] || $SUDO cp "$OMNI" "$BACKUP"

(cd "$WORK/omni" && zip -qr9XD "$WORK/omni.new.ja" ./*)
$SUDO cp "$WORK/omni.new.ja" "$OMNI"

echo "Fertig. Thunderbird mit geleertem Cache starten:  thunderbird -purgecaches"
