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

`thunderbird-folderpane-total-count.patch` ändert
`comm/mail/base/content/about3Pane.js`:

1. Die Abbruchbedingung bei gleichen Werten entfällt.
2. Der Wert wird 250 ms später noch einmal gelesen
   (`scheduleTotalCountRefresh`).
3. Für Papierkorb und Spam wird der Wert auch bei "Nachricht hinzugefügt/entfernt"
   und noch einmal nach 3 Sekunden neu gelesen (IMAP meldet die endgültige Zahl
   nicht immer mit einer eigenen Benachrichtigung).
4. Die Summe der Smart-Ordner wird aus den echten Ordnern berechnet
   (`_updateSmartFolderTotals`), bei Änderungen und beim Ein- und Ausklappen.

## Einbau ins PKGBUILD (wer selbst baut)

Datei neben das PKGBUILD legen und in `source=(...)` eintragen samt
Prüfsumme. `prepare()` wendet alle `*.patch` aus `source` mit `patch -Np1`
an.

`thunderbird-folderpane-tooltip.patch` ändert
`comm/mail/base/content/widgets/folder-tree-row.mjs`: Das Infofenster
(Tooltip) der Ordnerzeile wurde nur bei Änderung der ungelesenen Nachrichten
neu gebaut und zeigte deshalb eine veraltete Gesamtzahl. Es wird jetzt auch
bei Änderung der Gesamtzahl neu gebaut.

## Ohne Neubau einspielen (empfohlen)

Thunderbird muss beendet sein. Das Skript spielt den Patch in die
`omni.ja` ein, legt ein Backup `omni.ja.orig` an und bricht ab, wenn der
Patch nicht zur installierten Version passt:

```bash
git clone https://github.com/schinfo/thunderbird
cd thunderbird
./patch-omni.sh
thunderbird -purgecaches
```

Original wiederherstellen:

```bash
./patch-omni.sh restore
```

Nach jedem Thunderbird-Update muss das Skript erneut ausgeführt werden.

## C++-Patch (nur beim Selbstbauen, getestet)

`thunderbird-imap-emptytrash-counts.patch` ändert
`comm/mailnews/imap/src/nsImapMailFolder.cpp` (Quelltext 162.0, `patch -Np1`,
mit Thunderbird 162.0 gebaut und getestet: Zahlen springen nach "Papierkorb leeren" sofort auf 0).

Ursache im Kern: `nsImapMailFolder::EmptyTrash` löscht Summary-Datei und
Speicher (`DeleteStorage`), setzt aber den zwischengespeicherten Zähler
(`mNumTotalMessages`) nie zurück und meldet nichts. Er stimmt erst nach einem
Neustart wieder. Erster Testbau (v1, nur `UpdateSummaryTotals`): Zahl blieb
stehen. Vermutung: `SetDBTransferInfo` stellt die alten Zähler wieder her und
der anstehende Zähler (`mNumPendingTotalMessages`) bleibt, weil die URL-Rückmeldung
beim Leeren mit Listener nicht beim Ordner ankommt. Der Patch (v2) setzt danach
Datenbank-Zähler, anstehende Zähler auf 0 und ruft `UpdateSummaryTotals(true)`
auf, damit die Oberfläche benachrichtigt wird.
Wirkt nicht über `omni.ja`, nur im Build.

## Nachrichtenliste nach "Papierkorb leeren" neu aufbauen (getestet)

`thunderbird-folderpane-emptytrash-view.patch` ändert
`comm/mail/base/content/about3Pane.js`: Nach "Papierkorb leeren" im
Ordnerkontextmenü wird die Nachrichtenliste eines angezeigten Papierkorbs
(auch des Sammel-Papierkorbs) nach 1,5 s und, falls noch Zeilen da sind, nach
5 s neu aufgebaut (`folderPane._onSelect()`). Behebt die bekannte
Einschränkung unten. Steht im Skript `patch-omni.sh`. Mit Thunderbird 162 getestet: die Liste ist nach
rund 1,5 s leer.

## Optional: feste Spalten (Ungelesen, Gesamt, Größe)

`thunderbird-folderpane-columns.patch` ändert das Stylesheet
`chrome/classic/skin/classic/messenger/about3Pane.css` (in der `omni.ja`).
Die drei Werte stehen rechtsbündig in festen Spalten untereinander. Die Breiten
stehen oben im angehängten Block als `--folderpane-col-*-width` und lassen
sich dort ändern. Spalten, die in der Ordnerleiste ausgeblendet sind, belegen
keinen Platz. Noch nicht in `patch-omni.sh` enthalten, Einspielen von Hand:

```bash
cd <entpackte omni.ja>
patch -p0 chrome/classic/skin/classic/messenger/about3Pane.css < thunderbird-folderpane-columns.patch
```

Stand: in Thunderbird 162 getestet. Im PKGBUILD wird der CSS-Block als eigene
Datei an `about3Pane.css` im Quelltext angehängt (statt `patch`).

## Stand

Mit Thunderbird 162 (Arch Linux, IMAP) getestet: Gesamtzahlen von Papierkorb
und Smart-Ordner stimmen nach Löschen und Leeren sofort, das Infofenster passt
zur Zahl. Beide Patches sind gegen den Quelltext 161.0 geprüft (`patch -Np1`).

Die frühere Einschränkung (Nachrichtenliste im Sammel-Papierkorb zeigt gelöschte
Nachrichten weiter) behebt der Listen-Patch oben.
`patch-omni.sh` ist mit einer Test-`omni.ja` geprüft (einspielen, zweiter
Aufruf, wiederherstellen).
