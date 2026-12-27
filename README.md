# Thunderbird: Gesamtzahl der Nachrichten in der Ordnerleiste

Patch für Thunderbird (getestet mit 162, Arch Linux, IMAP-Konten, Smart-Ordner-Ansicht).

## Problem

Die Anzeige der Gesamtzahl der Nachrichten (Spam, Papierkorb) wurde beim
Löschen oder Leeren nicht sofort aktualisiert. Sie stimmte erst nach einem
Wechsel in einen anderen Ordner und zurück. Beim zusammengefassten
Papierkorb (Smart-Ordner) kamen zusätzlich falsche Werte (z. B. 4 oder 5
statt 1) beim Ein- und Ausklappen dazu.

## Ursache

- `folderListener.onFolderIntPropertyChanged` in `about3Pane.js` brach bei
  `TotalMessages` ab, wenn alter und neuer Wert gleich waren.
- Die Gesamtzahl eines Smart-Ordners steht in einer virtuellen
  Ordner-Datenbank, die erst beim Anklicken aktualisiert wird. Beim
  Auf- und Zuklappen las die Zeile diesen veralteten Wert erneut.

## Lösung

`thunderbird-folderpane-total-count.patch` ändert nur
`comm/mail/base/content/about3Pane.js`:

1. Die Abbruchbedingung bei gleichen Werten entfällt.
2. Der Wert wird 250 ms später noch einmal gelesen
   (`scheduleTotalCountRefresh`).
3. Die Summe der Smart-Ordner wird aus den echten Ordnern berechnet
   (`_updateSmartFolderTotals`), bei Änderungen und beim Ein- und Ausklappen.

## Einbau ins PKGBUILD

Datei neben das PKGBUILD legen und in `source=(...)` eintragen samt
Prüfsumme. `prepare()` wendet alle `*.patch` aus `source` mit `patch -Np1`
an.

## Schnelltest ohne Neubau

Die Änderung lässt sich in `omni.ja` testen
(`chrome/messenger/content/messenger/about3Pane.js`, `patch -p0`).

## Stand

Einzelpatches gegen 162 in `omni.ja` getestet. Der zusammengefasste Patch
ist gegen den Quelltext 161.0 geprüft (`patch -Np1`).
