# Changelog

Format nach [Keep a Changelog](https://keepachangelog.com/de/), Versionierung nach SemVer. Die Versionen bis 0.2.x entstanden im Gesamt-Repo (damals gemeinsam mit dem Hauptaddon); Daten stammen aus dessen Änderungsprotokoll.

## [Unveröffentlicht]
### Geändert
- `.pkgmeta`: `manual-changelog` auf `CHANGELOG.md`; das Changelog (neueste Version oben) liegt jetzt im Release-Paket. Der Release-Workflow packt es ebenfalls mit.
- **`.toc` liegt an der Repo-Wurzel** (kein Unterordner mehr): Repo = Addon. Release-Workflow packt die Wurzel in einen Ordner mit dem Addon-Namen und lässt README/CHANGELOG/VERSION/Doku weg; `.pkgmeta` für andere Packer ergänzt. Die Dateien wurden mit `git mv` verschoben (Historie bleibt).
- Release-Workflow führt keine Tests mehr aus (nur Packen); Tests laufen lokal über das Tools-Repo.
- **Repo enthält nur noch das Addon:** `tests/` und `tools/` sind in das Repo [wow-guildhorizon-tools](https://github.com/ITWebSystems/wow-guildhorizon-tools) umgezogen (Ordner `raidguide/`), damit der automatische Packer nur das Addon sieht; hier ignoriert. Tests: `./run-tests.sh raidguide` im Tools-Repo.
- Test-Suche nach dem Hauptaddon nur noch in `../wow-guildhorizon-addon` (Ordner umbenannt, vorher auch `../wow-stonefield-addon`).
- Eigenes Repository `wow-guildhorizon-raidguide` (zuvor Ordner im Repo des Hauptaddons). Tests laden das Hauptaddon aus einem separaten Checkout (`GH_MAIN`). Release-Workflow für ZIP-Entwürfe ergänzt.

## [0.2.2] – 2026-12-05
- Neue Warcraft-Oberfläche im Stil des Hauptaddons (Themes Allianz/Horde).

## [0.2.1] – 2026-12-02
- Lesbarer: größere Schrift, echte Gegenstands-Tooltips mit Symbolen.

## [0.2.0] – 2026-12-02
- Getrennt in Raids und Dungeons; Dungeon Scholomance mit Eingang, Bossen, Quests und Loot.

## [0.1.1] – 2026-12-02
- Karte von Onyxias Hort als Hintergrund.

## [0.1.0] – 2026-12-02
- Erster Stand: Onyxia als Animation mit Phasen, dein Job je Klasse und Rolle, Gilden-Übersicht.

