# Couch Contest

Lokale Battles für ReSkate (skate. mit ReSkate-Launcher): mehrere Spieler teilen sich einen Controller und
einen Skater und sind reihum dran. Hervorgegangen aus „Regale“; der Ausbau zu Line Battle und Spot Battle
und die Veröffentlichung auf Thunderstore sind in `PLAN.md` geplant. Diese README beschreibt den
aktuellen Stand (Hotseat mit Runden und Versuchen). Lizenz: MIT (`LICENSE`).

## Regeln

- Nach **jedem Versuch** ist der nächste Spieler dran. Eine Runde hat je Spieler mehrere Versuche (Menü
  „Attempts“, 1–9, Standard 3): erst alle mit Versuch 1, dann alle mit Versuch 2 usw.
- Jede Runde beginnt ein **zufällig gezogener Spieler** (nicht der, der zuletzt dran war), danach geht es
  reihum. Auf der Karte laufen die Namen kurz durch, bis der Startspieler stehen bleibt.
- Jeder Versuch beginnt auf Knopfdruck: Karte mit dem Namen, **A** (PlayStation: Kreuz) drücken, dann „Go“.
  Steht der Skater nicht am Startpunkt, springt er zurück (Menü „Return to start“):
  - **Marker** (Standard): das Plugin tippt für das Spiel kurz **D-pad oben** (über `reskate.input.write`,
    0,6 s nach dem A, weil die Eingabesperre der Karte 0,5 s nachwirkt), das Spiel springt selbst zum
    Session-Marker. So bleibt der Zustand am Marker erhalten, z. B. ein Drop-in an einer Kante.
  - **Teleport**: das Plugin setzt den Skater an die gemerkte Stelle (`reskate.skater.teleport`). Achtung:
    das baut den Skater neu auf; an einer Drop-in-Kante friert er dann ein (im Spiel nachgestellt).
  - **Off**: kein Zurücksetzen.
- Ein Versuch endet, wenn
  - der Skater stürzt (Bail). A zählt erst, wenn er wieder steht.
  - der Skater vom Board absteigt (länger als 0,4 s, Zustand `off_board`). Das zählt wie ein Sturz. Wer zu
    Fuß startet, darf erst aufsteigen: Absteigen zählt erst, wenn man im Versuch schon gefahren ist.
  - man zum Session-Marker zurückspringt.
  - die Zeit abläuft (Menü „Time“: Off, 30 s, 45 s, 1 min, 1:30, 2 min, 3 min, 5 min; Standard 1 min).
    Dann springt der Skater zum Startpunkt zurück.
- Startpunkt: die Stelle, an der man zuletzt einen Session-Marker gesetzt hat oder zu ihm zurückgesprungen
  ist, vorher die Stelle beim Spielstart. Die API liefert die Marker-Position nicht direkt, darum merkt sich
  das Plugin die Skater-Position bei diesen Ereignissen. Beim Levelwechsel wird er verworfen; dann gilt die
  Stelle, an der der nächste Versuch beginnt.
- Zurückgesprungen wird nur, wenn der Skater mehr als 4 m vom Startpunkt weg ist. Beim Teleport gelten über
  400 m Abstand als anderer Level: kein Teleport, neuer Startpunkt.
- Gewertet wird je Runde die beste Line aus den Versuchen des Spielers:
  - Eine Line zählt, sobald sie abgeschlossen ist (Line-Timer abgelaufen), oder wenn beim Rücksprung zum
    Marker bzw. beim Zeitende eine Line läuft.
  - Eine Line, in der man stürzt oder absteigt, zählt **bis zum Sturz** (höchster erreichter Wert;
    abschaltbar nur per Konsole mit `contest bailcount off`).
  - Line-Wert = Punkte × Multiplikator (umschaltbar mit `contest multi off`).
- Die Gesamtpunkte sind die Summe der Rundenbestwerte. Am Ende gewinnt die höchste Summe.

## Installation

- `./install.sh` kopiert `mod/CouchContest` nach `/mnt/Games2TB/ReSkate/Mods/CouchContest`.
- Beim ersten Spielstart fragt ReSkate, ob das Plugin seine Rechte bekommt (Overlay, Tricks, Skater-Ereignisse,
  Marker, Eingabe, Konsole, Speicher). Zustimmen.
- Der Ordnername darf keinen Bindestrich enthalten. Sonst hält ReSkate ihn für ein Thunderstore-Paket und
  startet das Plugin nicht.
- Damit das Plugin nach jedem Update ohne neue Abfrage aktiv bleibt: Plugin developer mode einschalten
  (Launcher-Einstellung „Plugin developer mode“, Konsole `plugin dev on` oder
  `"plugin_developer_mode": true` in `/mnt/Games2TB/ReSkate/ReSkate.settings.json`).
- Wurde die Abfrage einmal verneint, steht in
  `…/compatdata/3354750/pfx/drive_c/users/steamuser/AppData/Local/ReSkate/plugin_approvals.json` bei
  `Couch Contest` `"on": false`. Wieder einschalten: ReSkate-Menü (Einfg) bei den Plugins oder Konsole `plugin on Couch Contest`.

## Bedienung

Die Oberfläche im Spiel ist englisch.

- **Select zweimal schnell drücken** öffnet das Menü (Select = kleine Taste mit den zwei Kästchen, ReSkate
  nennt sie „Back“).
  - Einmal tippen öffnet weiterhin die Karte, ca. 0,3 s verzögert. Halten öffnet weiterhin den Replay-Editor.
  - Im Menü bekommt das Spiel keine Eingaben. Steuerkreuz wählt, links/rechts ändert Zahlen, A wählt aus,
    B oder Select schließt.
  - Menüpunkte: Start / New game, Players, Rounds, Attempts, Time, Player 1–8 (Namen), Return to start
    (Marker/Teleport/Off), Multiplier, Sound, Scoreboard, Frame rate, Turn off Couch Contest; während eines Spiels:
    Skip turn, End game.
  - Solange die Karte zu sehen ist, bekommt das Spiel keine Eingaben.
- **Couch Contest aus/an:** im Menü „Turn off Couch Contest“. Aus heißt: kein Overlay, keine Regeln, das Spiel bekommt
  alle Tasten. Nur Select bleibt abgefangen: ein Tipp geht weiter um 0,3 s verzögert an die Karte, und
  **Select doppelt tippen schaltet Couch Contest wieder an**. Ein laufender Versuch wird beim Ausschalten nicht
  gewertet und beginnt danach neu. Konsole: `contest off` / `contest on`.
  - Namen: Bildschirmtastatur, A tippt, X löscht, Start fertig, B abbrechen.
- Tastatur: Strg+F5 öffnet/schließt das Menü.
- Konsole (Taste `^`): `contest start [players] [rounds]`, `names A B C`, `players N`, `rounds N`,
  `on`, `off`, `attempts N`, `time S` (0 = aus), `return marker|teleport|off`, `skip`, `reset`, `sound [on|off]`, `hide`, `fps [on|off]`, `multi on|off`, `bailcount on|off`, `status`.

## Gestaltung

- Das Overlay fügt sich ins HUD von skate. unten links ein (Multiplikator-Kreis, Punkte, „LINE:“ mit
  gelb-orangem Pinselstrich):
  - Keine Kästen, weiße Montserrat ExtraBold/SemiBold mit Schatten (die Schriften, die ReSkate passend zum
    skate.-HUD mitbringt; die Originalschrift des Spiels lässt sich nicht einbinden).
  - Orange `#f88010` für Beschriftungen wie „LINE:“, Gelb `#f8b800` (unten `#f8a008`) für den Pinselstrich,
    gemessen an Screenshots bei 2560×1440. Alle Werte in der Token-Tabelle `T` in `plugin/ui/tokens.lua`.
  - Nur das Menü (Select doppelt) behält einen dunklen Kasten, in denselben Farben.
- Elemente:
  - Couch-Contest-Spalte links, bündig mit den Trick-Namen des Spiels (x 137 bei 1080 Zeilen), rechts bündig mit
    dem Ende des Line-Strichs (x 368), über den Meldungen des Spiels („Returned to Marker“):
    - Kopf in Orange: `ROUND 2/5   TRY 2/3`, rechts die Uhr (die letzten 10 s rot und pulsierend, die
      letzten 5 s tickend).
    - Je Spieler Name und Gesamtpunkte; der aktive Spieler weiß mit Pinselstrich darunter und „+Punkte“
      dieser Runde in Orange, die anderen gedämpft.
  - Karte vor jedem Versuch in der Mitte, ohne Kasten: was passiert ist, groß der Name mit Pinselstrich, der
    sich aufzieht, darunter `TRY 2/3` bzw. `STARTS THIS ROUND` und „Press A to drop in“. Bei neuer Runde
    laufen die Namen durch, nach einem Sturz wackelt sie, ein neuer Bestwert zeigt `NEW BEST`.
  - „GO“ mit Pinselstrich beim Start eines Versuchs.
  - Sturz, Absteigen, Zeitende: schmale rote Bildschirmränder, die verblassen.
  - Ergebnis in der Mitte: `FINAL`, „Name wins“ mit Pinselstrich, Rangliste, Konfetti in Gelb/Orange/Weiß.
- Sound (Menü „Sound“): eigene Effekte in `mod/CouchContest/sfx/`, synthetisch erzeugt mit
  `python3 tools/make_sfx.py` (braucht numpy). Klang: dunkel und trocken, tiefe Schläge, gefiltertes
  Rauschen, gedämpfte Akkorde mit etwas Hall: `go`, `bail`, `timeup`, `tick`, `ready`, `best`, `win`.

## Leistung

- Das Plugin schreibt alle 10 s eine Zeile `Couch Contest FPS: … im Schnitt, längstes Bild … ms` ins
  ReSkate-Log (`/mnt/Games2TB/ReSkate/logs/ReSkate.log`).
- Spieleinstellung VSync muss auf „An“ stehen. „1/2“, „1/3“, „1/4“ zeigen nur jedes 2./3./4. Bild
  (bei 60 Hz also 30/20/15 FPS).
- Die Debug-Protokolle des Dual-Stick-Mods (`InputLog`, `StockInputLog`, `PreciseInputLog`, `StateLog` in
  `session_controls.ini`) bleiben aus.

## Aufbau

- `mod/CouchContest/reskate-plugin.json`: Plugin-Manifest (API 1, Rechte).
- `mod/CouchContest/manifest.json`: Paketdaten im Thunderstore-Format.
- `mod/CouchContest/LICENSE`: MIT (auch im Projektordner).
- `mod/CouchContest/plugin/`: das Plugin in Luau, aufgeteilt in Module (`require` löst Pfade relativ zu
  diesem Ordner auf, jedes Modul läuft einmal):
  - `main.lua`: lädt die Module, zeichnet, misst die Bildrate.
  - `ctx.lua`: gemeinsamer Table `C`. Jedes Modul trägt am Ende ein, was andere brauchen (`C.name = name`),
    und holt sich `cfg`, `G`, `T`, `M`, `pad` als lokale Referenz.
  - `settings.lua`: Einstellungen `cfg`, Laden/Speichern (übernimmt einmal `regale_config`), Spielernamen.
  - `core/state.lua` (Spielzustand `G`), `core/marker.lua` (Startpunkt, Rücksprung), `core/game.lua`
    (Runden, Versuche, Line-Wertung, Spielereignisse), `core/input.lua` (Controller, Select-Doppeltipp,
    Karte).
  - `ui/tokens.lua`, `ui/hud.lua`, `ui/cards.lua`, `ui/menu.lua`: Gestaltung, HUD-Spalte, Karten und Ergebnis,
    Menü mit Bildschirmtastatur.
  - `audio.lua` (Soundeffekte), `console.lua` (Befehl `contest`).
- `mod/CouchContest/sfx/`: Soundeffekte (WAV), `tools/make_sfx.py` erzeugt sie.
- `test/sim.lua`: Simulation mit einer nachgebauten `reskate`-API, `lua test/sim.lua` (lädt die Module über
  `package.path`).

## Verwendete ReSkate-API

Quelle: github.com/Dingo-Shenanigans/ReSkate, `Extension/Plugins/`.

- `reskate.score.current()` → `line`, `multiplier`, `in_trick`, `timer` … (Recht `events.tricks`)
- Ereignisse `line_broken` (`reason`: slam/wipeout), `bail`, `bail_end` (Recht `events.skater`)
- `reskate.marker.events()` → Liste aus `"saved"` / `"returned"` seit dem letzten Abruf (Recht `marker.read`)
- `draw`-Ereignis mit `d:text`, `d:rect`, `d:size` (Recht `overlay`)
- `reskate.input.game_buttons(hidden, held, pause)`: `hidden` versteckt Tasten vor dem Spiel, `pause` sperrt
  alle Eingaben für 0,5 s ab dem letzten Aufruf (laufend erneuern). `held` drückt **nichts** für das Spiel
  (überschneidet es sich mit `hidden`, sperrt ReSkate sogar alle Tasten).
- `reskate.input.write({buttons = {...}})` (Recht `input.write`): ersetzt den Controller für 100 ms, je Tick
  erneuern, `write(nil)` gibt ihn zurück. Damit drückt das Plugin D-pad oben (Marker) und Select (Karte).
- `reskate.input.bind` + Ereignis `action`, `reskate.console.command`, `reskate.storage`
- `reskate.skater.get()` (Recht `skater.read`) und `reskate.skater.teleport(pos, heading, {on_board = true})`
  (Recht `skater.teleport`, höchstens 2 pro Sekunde, in fremden Online-Sessions evtl. vom Host gesperrt)
- `reskate.audio.play(path, {clear = true, volume})`, `reskate.audio.preload` (Recht `audio`, WAV aus dem
  Plugin-Ordner)
- `reskate.skater.state()` → `riding`, `air`, `grinding`, `wipeout`, `off_board`, `planted` … (Recht `events.skater`)
- Ereignisse `level_loaded`, `level_unloading`
