#!/usr/bin/env bash
# Spielt die Patches für die Gesamtzahl in der Ordnerleiste in die omni.ja von Thunderbird ein.
# Aufruf:  ./patch-omni.sh [apply|restore] [Pfad/zur/omni.ja]
# Thunderbird muss beendet sein. Nach jedem Thunderbird-Update erneut ausführen.
set -euo pipefail

MODE="${1:-apply}"
OMNI="${2:-/usr/lib/thunderbird/omni.ja}"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP="$OMNI.orig"

# Patch-Datei | Zieldatei in der omni.ja | Erkennungstext (bereits eingespielt?)
PATCHES=(
  "thunderbird-folderpane-total-count.patch|chrome/messenger/content/messenger/about3Pane.js|_updateSmartFolderTotals"
  "thunderbird-folderpane-tooltip.patch|chrome/messenger/content/messenger/folder-tree-row.mjs|Keep the tooltip (aria label)"
  "thunderbird-folderpane-emptytrash-view.patch|chrome/messenger/content/messenger/about3Pane.js|Rebuild the view once the server has"
)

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
for entry in "${PATCHES[@]}"; do
  IFS='|' read -r pf _ _ <<< "$entry"
  [ -f "$DIR/$pf" ] || { echo "Patch fehlt: $DIR/$pf" >&2; exit 1; }
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

mkdir "$WORK/omni"
# unzip meldet bei omni.ja eine harmlose Warnung (Exit-Code 1)
(cd "$WORK/omni" && unzip -q "$OMNI") || [ $? -le 1 ]

TODO=()
for entry in "${PATCHES[@]}"; do
  IFS='|' read -r pf target marker <<< "$entry"
  if grep -qF "$marker" "$WORK/omni/$target"; then
    echo "Bereits eingespielt: $pf"
    continue
  fi
  # Erst trocken testen, damit nichts halb geändert wird.
  (cd "$WORK/omni" && patch --dry-run -p0 "$target" < "$DIR/$pf" >/dev/null) \
    || { echo "Patch passt nicht auf diese Thunderbird-Version: $pf" >&2; exit 1; }
  TODO+=("$entry")
done

[ ${#TODO[@]} -gt 0 ] || { echo "Nichts zu tun."; exit 0; }

for entry in "${TODO[@]}"; do
  IFS='|' read -r pf target _ <<< "$entry"
  (cd "$WORK/omni" && patch -p0 "$target" < "$DIR/$pf")
done

[ -f "$BACKUP" ] || $SUDO cp "$OMNI" "$BACKUP"

(cd "$WORK/omni" && zip -qr9XD "$WORK/omni.new.ja" ./*)
$SUDO cp "$WORK/omni.new.ja" "$OMNI"

echo "Fertig. Thunderbird mit geleertem Cache starten:  thunderbird -purgecaches"
