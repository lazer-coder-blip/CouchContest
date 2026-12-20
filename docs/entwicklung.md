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
  (`G.setting`): seine nächste Kombo, die er steht, ist der Spot.
  - Bahn einer Kombo: Skater-Positionen (alle 100 ms in `G.trail`) vom ersten Trick (`trick_started`,
    sonst Anspringen des Line-Zählers − 1 s) bis 150 ms nach dem letzten (`trick_landed` bzw. letzter
    Anstieg des Zählers), höchstens 40 Punkte. Die Bahn der vorgelegten Kombo ist `G.spot_path`, die
    Tricknamen `G.spot_tricks`.
  - Vorlegen gestürzt, abgestiegen oder Zeit um: ohne Wertung noch einmal (`set_failed`). Gestanden: zählt
    als sein Versuch 1 (`set`). „Skip turn“ beim Vorlegen: zurück zur Spot-Wahl.
  - Die anderen: Eine Kombo zählt, wenn eine ihrer Positionen (Aufzeichnung, `trick_started.at`,
    `trick_landed.started_at/landed_at`) der Spot-Bahn auf `spot_radius` nahekommt (Menü „Spot size“,
    Standard 3 m; `G.combo.near`). Sonst „MISSED THE SPOT“, der Versuch läuft weiter.
  - Zeit Standard 20 s (`spot_time`), beim Vorlegen mindestens 45 s.
  - Die Spot-Bahn wird als Linie in die Welt gezeichnet (`d:world_line`), gelb, sobald die laufende Kombo
    trifft. Die Positionen sind Körpermitte, nicht Boden: ein Ring „am Boden“ schwebte auf Hüfthöhe.
- Wertung beider Modi: Punkte × Multiplikator (Menü „Multiplier“). Eine Line mit Sturz oder Absteigen zählt
  bis zum Sturz (`contest bailcount off` schaltet das ab). Beim Zeitende zählt die laufende Line.
- Absteigen (`off_board` länger als 0,4 s) zählt wie ein Sturz, aber erst, wenn man im Versuch gefahren
  ist (zu Fuß starten ist erlaubt).
- Levelwechsel: Spot verworfen, die Runde geht zurück zur Spot-Wahl (Grund `level`).

## Bedienung

- Select doppelt tippen: Menü. Einmal tippen geht (0,3 s verzögert) an die Karte, Halten an den
  Replay-Editor. Ist Couch Contest aus, schaltet der Doppeltipp es wieder an.
- Menü ohne Battle: Start battle (nur A), Mode, Players, Rounds, Attempts, Spot size (Spot Battle), Time,
  Player 1–8 (Namen über Bildschirmtastatur), Multiplier, Sound, Scoreboard, Frame rate, Last battle,
  Turn off Couch Contest. Während eines Battles: Skip turn, End battle.
- Strg+F5 öffnet das Menü. Konsole: `contest help`.

## Gestaltung

- Das Overlay fügt sich ins HUD von skate. unten links ein: keine Kästen, weiße Montserrat ExtraBold mit
  Schatten (ReSkates Schrift passend zum skate.-HUD), Orange `#f88010` wie „LINE:“, Gelb `#f8b800`/`#f8a008`
  wie der Pinselstrich. Alle Werte in `T` in `plugin/ui/tokens.lua`.
- HUD-Spalte links (x 137–368 bei 1080 Zeilen) über den Meldungen des Spiels: Modus, rechts Runde bzw. Uhr,
  je Spieler Name und Summe; der Aktive (bzw. Wählende, Rundensieger) mit Pinselstrich und „+Punkte“.
- Karten in der Mitte: Spot-Wahl (schrumpft nach 4 s zu einer Zeile, damit man frei fahren kann),
  Versuch („Press A to drop in“), Rundensieger, Ergebnis mit Konfetti. „GO“ mit Pinselstrich.
- Sturz/Zeitende: rote Bildschirmränder. Das Menü behält einen dunklen Kasten.
- Sound: `python3 tools/make_sfx.py` (numpy) erzeugt `go`, `bail`, `timeup`, `tick`, `ready`, `best`, `win`.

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
