# GuildHorizon_RaidGuide

**Guide für WoW Forever: Raids (Onyxia als Animation mit deinem Job je Klasse) und Dungeons (Scholomance: Eingang, Bosse, Quests, Loot).**

Zusatz-Addon zu [GuildHorizon](https://github.com/ITWebSystems/wow-guildhorizon-addon) („Your Guild. Connected.“). Eigenes Repo seit der Aufteilung des früheren Gesamt-Repos; die Historie des Ordners ist erhalten.

**Version:** 0.2.2 · Start: `/ghrg` (auch `/raidguide`, `/gh guide`) · **Nur mit Mock-Tests geprüft – im echten Client noch NICHT verifiziert.**

## Installation
1. Das Hauptaddon **GuildHorizon** installieren (Pflicht-Abhängigkeit, `## Dependencies: GuildHorizon`).
2. Den Ordner `GuildHorizon_RaidGuide/` (oder die ZIP aus den Releases) neben `GuildHorizon/` nach `<WoW>/_forever_/Interface/AddOns/` legen, WoW komplett neu starten.

## Beschreibung
**GuildHorizon_RaidGuide** ist ein Guide, getrennt in **Raids** und **Dungeons** (Knöpfe in der Kopfzeile; `/ghrg raids`, `/ghrg dungeons`), als **nachladbares** Zusatz-Addon (Ordner `GuildHorizon_RaidGuide/`). **Pflicht-Abhängigkeit ist GuildHorizon** (`## Dependencies: GuildHorizon` plus Laufzeitprüfung); Mitglieder und Klassen kommen nur über `GuildHorizonAPI`.
- **Starten:** Knopf **„RaidGuide laden/öffnen“** in der Kopfzeile des GuildHorizon-Fensters oder `/gh guide` (auch `/ghrg`, `/raidguide`; `/ghrg magier` wählt gleich eine Klasse). Nach dem ersten Laden lädt GuildHorizon es beim Start mit (`/gh guide autoload off`).
- **Onyxia (erster Boss):** animierte Draufsicht auf die Karte von Onyxias Hort (Kartenbild `Media/lair.tga`, `make_raidguide_map.py` (Tools-Repo, `raidguide/tools/`); Motiv Blizzard Entertainment, aus dem Bildmaterial von classicwowforever.com) (Abspielen, Pause, „Von vorn“, Tempo 0,5×/1×/2×, Zeitleiste zum Ziehen, Sprung zu Pull/Phase 1–3). Figuren für Main-Tank, Whelp-Tanks, Nahkampf, Fernkampf, Heiler und Whelps bewegen sich weich durch die Phasen; Gefahrenflächen (Flame Breath, Tail Sweep, Deep Breath, Eruption), Feuerball-Ring, Furcht beim Bellowing Roar und eine Ereigniseinblendung. **Du** bist als Ring in Klassenfarbe markiert.
- **Dein Job je Klasse:** Reiter **„Mein Job“** (Klasse und Rolle wählen, Aufgabe in jeder Phase, „Das tötet dich“ – Klick spielt die Szene), **„Klassen“** (Matrix: welche Klasse welchen Job übernehmen kann, dazu wie viele Mitglieder deiner Gilde je Job und Fear Ward/Tremor Totem), **„Gilde“** (Mitglied anklicken → dessen Klasse und mögliche Jobs). „Mein Charakter“ übernimmt deine Klasse aus der Gilde.
- **Dungeons (seit 0.23.0):** links die sieben Dungeons der Quelle (Maraudon bis Düsterbruch, Stufenbereiche), rechts je Dungeon die Kapitel **Eingang** (Anreise Allianz/Horde, Lage, Vorbereitung), **Bosse** (Art, Taktik, Rollenhinweise, Beute, „Bis hier: X Drops“), **Quests** (Filter Allianz/Horde, alle Schritte mit Orten, Belohnungen, Ruf), **Loot** (komplette Tabelle mit Klassenfilter; echter Blizzard-Tooltip des Gegenstands mit Symbol, dazu die Zahl der Gildenmitglieder, die ihn tragen können; Shift-Klick fügt den Link in den Chat ein) und **Hinweise** (was sich ändern kann, Questgeber, Quellen). Übernommen ist bisher **Scholomance** ([classicwowforever.com/de/dungeons/scholomance](https://classicwowforever.com/de/dungeons/scholomance/), Stand 8.11.2026, CC BY 4.0, Bildnachweis © Blizzard Entertainment); die anderen sechs stehen mit Stufenbereich in der Liste („noch ohne Daten“). Weitere Dungeons: `curl -sL https://classicwowforever.com/de/dungeons/<id>/ -o seite.html && python3 -I ../wow-guildhorizon-tools/raidguide/tools/make_dungeon_data.py seite.html <id>`, dann Datei in die `.toc` eintragen. Die Kämpfe sind laut Quelle die aus Classic und in Forever noch nicht auf Stufe 60 geprüft.
- **Quelle und Stand (Onyxia):** Inhalte frei ins Deutsche übertragen aus [classicwowforever.com/boss-guides/onyxia](https://classicwowforever.com/boss-guides/onyxia/) (Stand der Seite 17.11.2026, Raid ab 9.12.2026; **CC BY 4.0**, Namensnennung im Fenster und hier). Die Klassen→Rollen-Zuordnung stammt aus der Klassenauswahl dieser Seite; dass jede Tank-Klasse sowohl Main- als auch Whelp-Tank sein kann, ist daraus abgeleitet. Die **Zeitleiste (30 s) ist wie auf der Seite komprimiert**; die Phasengrenzen in Sekunden und die Laufwege sind eine eigene, schematische Darstellung (nur Fireball 0:15, Deep Breath 0:17 und Eruption 0:25 nennt die Seite). **Im Spiel nicht geprüft** (Taktik, Raumform, Darstellung).
- Weitere Bosse: Eintrag in `RG.BOSSES` (`Data.lua`) und Laufwege in `Scene.lua`. Logo: `Media/logo.tga` (`make_raidguide_logo.py` (Tools-Repo, `raidguide/tools/`), Platzhalter-Logo; eigenes Bild über `--from-png`). Vorschau aus dem Mock: `T=17 lua5.1 ../wow-guildhorizon-tools/raidguide/tests/dump_rg.lua > rg.json && python3 ../wow-guildhorizon-tools/raidguide/tests/render_ui.py rg.json out.png`.

## Kompatibilität
| GuildHorizon_RaidGuide | GuildHorizon (Hauptaddon) | Schnittstelle |
| --- | --- | --- |
| 0.2.2 | ab 0.25.0 | `GuildHorizonAPI` Version 1 |

**Repo-Aufbau:** Die Repo-Wurzel *ist* das Addon (`GuildHorizon_RaidGuide.toc` liegt direkt im Wurzelverzeichnis, kein Unterordner). Zum Installieren aus dem Git-Checkout den Repo-Inhalt in einen Ordner `GuildHorizon_RaidGuide/` unter `Interface/AddOns/` kopieren oder besser die ZIP aus den Releases nehmen (enthält den Ordner `GuildHorizon_RaidGuide/`).

## Tests
`../wow-guildhorizon-tools/run-tests.sh raidguide` (Tests und Hilfsskripte liegen im Repo [wow-guildhorizon-tools](https://github.com/ITWebSystems/wow-guildhorizon-tools), nicht hier) – lädt zusätzlich das Hauptaddon aus einem Checkout von [wow-guildhorizon-addon](https://github.com/ITWebSystems/wow-guildhorizon-addon) (über den Staging-Ordner des Tools-Repos, `GH_MAIN` überschreibt). Das ersetzt keine In-Game-Tests.

## Release
Git-Tag `vX.Y.Z` löst den Workflow `.github/workflows/release.yml` aus: ZIP mit Ordner `GuildHorizon_RaidGuide/` an der Wurzel (Repo-Wurzel = Addon, ohne README/CHANGELOG/Doku; `.pkgmeta` für andere Packer vorhanden), **Release als Entwurf** (Vorabversion).

## Lizenz
Noch nicht festgelegt.
