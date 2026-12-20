# Couch Contest – Entwicklung

Deutsche Entwickler-Doku. Für Spieler: `README.md` (englisch). Ausbauplan: `PLAN.md`.

## Regeln im Detail

- Ein Battle hat Runden (Menü „Rounds“, Standard 3, 0 = endlos). Jede Runde:
  - **Spot-Wahl** (Phase `pick`): Runde 1 wählt ein ausgeloster Spieler (die Namen laufen kurz durch),
    danach der Sieger der letzten Runde (hat niemand gepunktet, wählt derselbe noch einmal).
    Das Spiel läuft dabei frei. Sobald das Spiel `saved` meldet (D-pad oben halten), ist die
    Skater-Position der Spot und die Runde beginnt.
  - Dann ist jeder reihum dran, **beginnend mit dem Wählenden**, so viele Durchgänge wie „Attempts“
    (Standard 2): erst alle mit Versuch 1, dann alle mit Versuch 2.
  - Rundenwert je Spieler: sein bester Versuch. Rundensieger: höchster Wert, bei Gleichstand wer ihn zuerst
    erreicht hat (`G.best_at`). Phase `round_end` zeigt ihn 3,5 s.
- Battle-Sieger: höchste Summe der Rundenwerte; bei Gleichstand mehr gewonnene Runden, sonst „It's a draw“.
- Ergebnis (Phase `over`) 12 s oder bis A, dann Phase `idle`: nichts im HUD. Menü „Last battle“ zeigt es
  wieder.
- Jeder Versuch: Karte mit Namen (Spiel gesperrt), **A** → das Plugin tippt für das Spiel kurz D-pad oben
  (0,6 s nach dem A, weil die Eingabesperre der Karte 0,5 s nachwirkt), das Spiel springt zum Marker, „GO“.
  Steht der Skater weniger als 4 m vom Spot entfernt, entfällt der Sprung.
- Während eines Versuchs ist **D-pad oben für das Spiel gesperrt**: Halten würde den Marker (den Spot)
  versetzen.
- **Line Battle:** Ein Versuch ist eine Line. Er endet, sobald der Line-Zähler sie bucht (`landed`), oder
  bei Sturz, Absteigen, Zeitende. Zeit Standard 60 s (Menü „Time“).
- **Spot Battle:** Der Marker ist nur der Startpunkt. Der Wählende **legt den Spot vor**
  (`G.setting`): sein nächster Trick, den er steht, ist der Spot.
  - Landung: `trick_landed` oder Anstieg des Zählers, während kein Trick läuft (`in_trick`). Kommt
    700 ms lang kein Sturz und steht der Skater (Zustand riding/grinding/planted/air), ist sie bestätigt
    (`check_landing`). Beim Vorlegen setzt das sofort den Spot, ohne auf das Ende der Line zu warten.
  - Hindernis: unter jedem Punkt der Bahn ein `reskate.world.raycast` 0,3 m über bis 4 m unter der
    Körpermitte (Recht `world.raycast`, höchstens 40 Strahlen, Limit 64 je Tick). Die Treffer
    (`G.spot_ground`) liegen auf Rail, Ledge, Treppe oder Boden.
  - Bahn einer Kombo: Skater-Positionen (alle 100 ms in `G.trail`) vom ersten Trick (`trick_started`,
    sonst Anspringen des Line-Zählers − 1 s) bis 150 ms nach dem letzten (`trick_landed` bzw. letzter
    Anstieg des Zählers), höchstens 40 Punkte. Die Bahn der vorgelegten Kombo ist `G.spot_path`, die
    Tricknamen `G.spot_tricks`.
  - Vorlegen gestürzt, abgestiegen oder Zeit um: ohne Wertung noch einmal (`set_failed`). Gestanden: zählt
    als sein Versuch 1 (`set`). „Skip turn“ beim Vorlegen: zurück zur Spot-Wahl.
  - Spot oder Anfahrt (`classify`, bei jeder Landung, Log „trick landed, spot/approach (...)“): Der Trick
    von seinem Absprung (`trick_started` bzw. `in_trick` steigt) bis zur Landung ist ein Spot, wenn er
    einen Grind enthielt (Zustand `grinding` in der Aufzeichnung), mindestens 1 s in der Luft war, der
    Boden unter Absprung und Landung (Raycast) mindestens 0,6 m auseinanderliegt (Treppe, Gap, Ledge
    hoch) oder unter der Bahn etwas mindestens 0,3 m höher lag als Absprung und Landung. Sonst Anfahrt
    (kleiner Ollie/Flip, kleine Treppe): wird ignoriert, auch kein „daneben“.
  - Die Spot-Bahn beginnt beim ersten Spot-Trick der Kombo (`combo.spot_t0` − 200 ms), nicht bei der
    Anfahrt.
  - Die anderen: Ein bestätigt gelandeter Spot-Trick zählt, wenn eine Position seiner Bahn der Spot-Bahn
    auf 2,5 m nahekommt (`SPOT_NEAR_M`, automatisch, kein Menüpunkt mehr). Sonst „MISSED THE SPOT“, der
    Versuch läuft weiter. Line-Ende und Sturz werten im Spot Battle nie (`line_counts`).
  - Zeit Standard 20 s (`spot_time`), beim Vorlegen mindestens 45 s.
  - Markierung dezent: feine, gestrichelte Linie 4 cm über den Raycast-Treffern, Querstriche an Anfang und
    Ende, Orange 55 %, gelb, sobald die laufende Kombo trifft; „SPOT“ klein nur vor dem Versuch. (Die
    Skater-Position ist Körpermitte: ein Ring an ihr schwebte auf Hüfthöhe, eine Linie an ihr störte.)
  - Wert = Line wie im HUD. Gelb wird die Markierung nur, wenn man in einem Trick (nicht beim Anrollen)
    am Spot ist.
- Wertung beider Modi: der Line-Wert wie im HUD. ReSkates `score.current().line` ist **schon mit dem
  Multiplikator verrechnet** (`trick_watch.h`); bis 0.3.1 multiplizierte das Plugin ein zweites Mal. Menü
  „Multiplier“ aus rechnet ihn heraus.
- Line-Ende: Zähler fällt auf 0, oder (falls `timer` je > 0 war) die Restzeit ist 300 ms lang 0, ohne dass
  ein Trick läuft. Ein alter Line-Wert zu Beginn eines Versuchs blockiert nicht mehr: gezählt wird, sobald
  der Zähler 0 zeigt oder sich ändert. Line-Enden und Spot-Treffer stehen im Log. Eine Line mit Sturz oder Absteigen zählt
  bis zum Sturz (`contest bailcount off` schaltet das ab). Beim Zeitende zählt die laufende Line.
- Absteigen (`off_board` länger als 0,4 s) zählt wie ein Sturz, aber erst, wenn man im Versuch gefahren
  ist (zu Fuß starten ist erlaubt).
- Levelwechsel: Spot verworfen, die Runde geht zurück zur Spot-Wahl (Grund `level`).

## Bedienung

- Select doppelt tippen: Menü. Einmal tippen geht (0,3 s verzögert) an die Karte, Halten an den
  Replay-Editor. Ist Couch Contest aus, schaltet der Doppeltipp es wieder an.
- Menü ohne Battle, in Gruppen (Überschriften nicht wählbar, werden übersprungen):
  - Start battle (nur A, größer)
  - Battle: Mode, Rounds, Attempts, Time (5 s bis 5 min in 5-s-Schritten, Taste halten wiederholt)
  - Players: bis zu 4, je Zeile der Name; A umbenennen (Bildschirmtastatur), X entfernen,
    „+ Add player“ fügt einen hinzu und öffnet gleich die Tastatur
  - Options: Multiplier, Sound, Scoreboard
  - Last battle, How to play, Turn off
- Während eines Battles: Skip turn, End battle, Options (Time, Sound, Scoreboard), How to play, Turn off.
- Bildrate nur noch per Konsole (`contest fps`). Alte gespeicherte Zeiten (0 = ohne, krumme Werte) werden
  beim Laden auf das 5-s-Raster gesetzt.
- Strg+F5 öffnet das Menü. Konsole: `contest help`.

## Gestaltung

- Das Overlay fügt sich ins HUD von skate. unten links ein: keine Kästen, weiße Montserrat ExtraBold mit
  Schatten (ReSkates Schrift passend zum skate.-HUD), Orange `#f88010` wie „LINE:“, Gelb `#f8b800`/`#f8a008`
  wie der Pinselstrich. Alle Werte in `T` in `plugin/ui/tokens.lua`.
- HUD-Spalte links (x 137–368 bei 1080 Zeilen) über den Meldungen des Spiels: Modus, rechts Runde bzw. Uhr,
  je Spieler Name und Summe; der Aktive (bzw. Wählende, Rundensieger) mit Pinselstrich und „+Punkte“.
- Karten in der Mitte: Spot-Wahl (schrumpft nach 4 s zu einer Zeile, damit man frei fahren kann),
  Versuch („Press A to drop in“), Rundensieger, Ergebnis mit Konfetti. „GO“ mit Pinselstrich.
- Sturz/Zeitende: rote Bildschirmränder.
- Menü im Stil des Pause-Menüs von skate.: links ein dunkler Verlauf (`d:gradient`, 760 px) statt eines
  Kastens, Titel „COUCH CONTEST“ (40), darunter Modus und Runde in Orange, Einträge in Großbuchstaben (24,
  Zeile 36), Werte in derselben Schrift und Höhe in einer Spalte bei x 430 (vorher saßen sie versetzt), Auswahl weiß mit gelbem Pinselstrich, ausgewählt gelb mit
  „<  >“. Scrollt mit der Auswahl. Seite „How to play“ im selben Stil (A/B zurück). Die
  Bildschirmtastatur behält ihren Kasten.
- Sound: `python3 tools/make_sfx.py` (numpy, fester Zufallsstartwert, also reproduzierbar) erzeugt `go`,
  `bail`, `timeup`, `tick`, `ready`, `best`, `win`, `spot` (Spot gesetzt, einrastende Quarte) und `round`
  (Rundensieg, Moll nach Dur).
- Tricknamen: aus `trick_landed.name`, sonst aus der Überschrift des Score-HUDs (`score.current().trick`);
  im ersten Test kamen über `trick_landed` keine Namen an.

## Aufbau

- `mod/CouchContest/`: das Paket (`reskate-plugin.json` mit Rechten, `manifest.json` im Thunderstore-Format,
  `LICENSE`, `sfx/`, `plugin/`).
- `plugin/` (Module, `require` relativ zu diesem Ordner, jedes läuft einmal; gemeinsamer Table `C` aus
  `ctx.lua`, am Modulende `C.name = name`):
  - `main.lua`: Laden, Zeichnen, Bildrate.
  - `settings.lua`: `cfg`, Laden/Speichern (übernimmt einmal `regale_config`), Modi, Zeitlisten.
  - `core/state.lua` (`G`, Phasen, Konstanten), `core/marker.lua` (Spot, Rücksprung), `core/game.lua`
    (Battle-Ablauf, Wertung, Ereignisse), `core/input.lua` (Controller).
  - `ui/tokens.lua`, `ui/hud.lua` (Spalte, Ring, Hinweise), `ui/cards.lua`, `ui/menu.lua`.
  - `audio.lua`, `console.lua`.
- `test/sim.lua`: Simulation mit nachgebauter `reskate`-API: `lua test/sim.lua`.
- `install.sh`: prüft alle Module mit `luac -p` und kopiert nach `$RESKATE_DIR/Mods/CouchContest`.
- `tools/package.sh`: prüft Module und Simulation, baut `dist/CouchContest-<version>.zip` (Ordner
  `CouchContest/` zum Entpacken nach `Mods/`). Release: `gh release create v<version> dist/...zip`.

## Verwendete ReSkate-API

Quelle: github.com/Dingo-Shenanigans/ReSkate, `Extension/Plugins/`.

- `reskate.score.current()` → `line`, `multiplier` … (Recht `events.tricks`)
- Ereignisse `trick_started` (`at`), `line_broken`, `bail`, `bail_end`, `level_loaded`, `level_unloading`
- `reskate.marker.events()` → `"saved"` / `"returned"` (Recht `marker.read`); die Marker-Position liefert
  die API nicht, darum gilt die Skater-Position bei `saved`.
- `reskate.skater.get()`, `reskate.skater.state()` (Rechte `skater.read`, `events.skater`)
- `reskate.input.game_buttons(hidden, held, pause)`: `hidden` versteckt Tasten vor dem Spiel, `pause` sperrt
  alle Eingaben 0,5 s ab dem letzten Aufruf. `held` drückt **nichts** für das Spiel.
- `reskate.input.write({buttons = {...}})` (Recht `input.write`): ersetzt den Controller für 100 ms, je Tick
  erneuern, `write(nil)` gibt ihn frei. So drückt das Plugin D-pad oben und Select.
- Zeichnen (`overlay`): `d:text`, `d:rect`, `d:poly`, `d:measure`, `d:world_line`, `d:world_text`.
  `d:world_circle` ist ein zur Kamera gedrehter Kreis, kein Ring am Boden.
- `reskate.audio.play/preload`, `reskate.storage`, `reskate.console.command`, `reskate.input.bind`.
- Kein Teleport mehr: `reskate.skater.teleport` baut den Skater neu auf und friert ihn an Drop-in-Kanten ein.

## Leistung

- Alle 10 s eine Zeile `Couch Contest FPS: …` im ReSkate-Log.
- VSync im Spiel auf „An“ (1/2, 1/3 halbieren/dritteln die Bildrate).
