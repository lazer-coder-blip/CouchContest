# Couch Contest – Plan für ein vollwertiges Local-Couch-Battle-Plugin

Stand: 2026-12-20, Entscheidungen eingearbeitet (siehe „Entscheidungen“). Schritt 1 (Umbenennung) ist
erledigt. Ausgangspunkt ist das Plugin „Regale“ (Hotseat mit Runden, Versuchen, Zeit, Start
per A, Rücksprung zum Session-Marker, HUD-Design unten links). Ziel: ein veröffentlichbares
ReSkate-Plugin „Couch Contest“ mit drei Spielmodi für mehrere Spieler an einem Controller, angeboten
über Thunderstore und damit im Mod Manager von ReSkate.

## Entscheidungen (2026-12-20)

- **Koop** heißt Couch-Koop: mehrere Spieler an einem Controller, reihum. Das ist das Grundprinzip aller
  Modi; einen eigenen Koop-Modus mit Team-Ziel gibt es nicht.
- **Line Battle:** Ein Versuch ist **eine Line** (eine Kombo vom Marker aus). Die Zeit macht den Versuch nur
  endlich, sie ist keine Wertung.
- **Spot Battle:** Ein Versuch ist **eine Kombo am Spot** (z. B. Air + Grind + Manual + Flip in einer Kette).
  Der **Multiplikator zählt** (Punkte × Multiplikator, wie im Line-Zähler).
- **Sieger:** Die meisten Punkte gewinnen (Summe der Rundenbestwerte). Der Rundensieger wählt trotzdem den
  nächsten Spot.
- **Veröffentlichung:** öffentlich auf GitHub, Lizenz MIT, Name und Owner `CouchContest`.

## Ziele

- Zwei Modi, beide für 1–8 Spieler an einem Controller (Couch-Koop, Hotseat):
  - **Line Battle:** Pro Versuch zählt eine Line vom Marker aus; die Zeit begrenzt den Versuch.
  - **Spot Battle:** Pro Versuch zählt eine Kombo, die am Spot beginnt (Punkte × Multiplikator).
- Ablauf einer Runde in den Battles:
  - Der Gewinner der letzten Runde (in Runde 1 ein zufällig gezogener Spieler) wählt den nächsten Spot bzw.
    Line-Start.
  - Die Runde startet, sobald er dort den Session-Marker setzt.
- Nach dem Battle verschwindet das Plugin komplett aus dem HUD. Ein neues Spiel startet man über das Menü
  (Select doppelt tippen).
- Das ganze Plugin passt sich dem sichtbaren UI von skate. an (wie die jetzige HUD-Spalte unten links).
- Sauber genug für Thunderstore:
  - Rechte so wenige wie möglich.
  - Englische Spieler-Doku, Icon, Changelog.
  - Getestet auf einer frischen Installation.

## Was die ReSkate-API dafür hergibt (geprüft im Quelltext)

- **Session-Marker:**
  - `reskate.marker.events()` meldet `saved` und `returned`. Ein `saved` startet die Runde.
  - Die Position liest das Plugin dabei mit `reskate.skater.get()` (Recht `skater.read`).
- **Rücksprung:** über das Spiel selbst. Das Plugin drückt mit `reskate.input.write` kurz D-pad oben
  (Recht `input.write`).
  - Funktioniert heute schon.
  - Behält den Zustand am Marker, z. B. einen Drop-in. Ein Teleport friert dort ein.
- **Line-Wert:** `reskate.score.current()` (`line`, `multiplier`), dazu die Ereignisse `line_broken`, `bail`,
  `bail_end` und der Zustand `reskate.skater.state()` (`off_board` usw.).
- **Einzelne Tricks:** Das Ereignis `trick_landed` liefert
  - `name`, `points`, `multiplier`,
  - `started_at` und `landed_at` (Weltpositionen),
  - `ms`.

  Damit lässt sich prüfen, ob ein Trick am Spot begonnen wurde. `reskate.tricks.feed` liefert auf Wunsch den
  vollen Trick-Text (Seite, Landung, Drehungen) für die Anzeige.
- **Spot im Spiel sichtbar machen:** `d:world_circle` zeichnet einen Ring in die Welt, `d:world_text` einen
  Text darüber.
- **Mehrere Dateien:** `require("modes/line")` lädt Module aus dem Plugin-Ordner (jedes läuft einmal).
- **Sound:** `reskate.audio.play` mit eigenen WAVs. **Schrift:** Montserrat von ReSkate, eigene Schriften
  wären über `"fonts"` im Manifest möglich.
- **Veröffentlichung:**
  - Ein Ordner mit Thunderstore-Namen (`Owner-Name`) führt Luau-Code nur aus, wenn Thunderstore das Paket in
    der Kategorie „Plugins“ der ReSkate-Community listet und die Moderatoren es nicht abgelehnt haben.
  - Ein noch nie hochgeladenes Paket läuft wie ein lokales Plugin.
  - Danach fragt ReSkate jeden Spieler einmal nach den Rechten (`plugin_listing.h`, `plugin_approval.cpp`).

## Spielregeln (Vorschlag)

### Gemeinsam für alle Modi

- **Spielerreihenfolge:** wie heute.
  - Nach jedem Versuch ist der Nächste dran.
  - Jede Runde beginnt ein gezogener bzw. der wählende Spieler, danach reihum.
- **Versuch:** Karte mit Namen → A → das Spiel springt zum Marker → „GO“.
  - Er endet bei Sturz, Absteigen, Rücksprung zum Marker oder Zeitende. Danach springt das Spiel zum Marker.
  - Diese Teile bleiben aus Regale.
- **Rundensieg:** Der beste Wert der Runde gewinnt die Runde und wählt den nächsten Spot. Bei Gleichstand wählt
  der, der den Wert zuerst erreicht hat.
- **Battle-Sieg:** die meisten Punkte, also die Summe der Rundenbestwerte über alle Runden. Bei Gleichstand
  entscheiden die gewonnenen Runden.
- **Spot wählen** (nur Battles):
  - Eine eigene Phase. Der HUD-Text sagt „Ari picks the spot“ und darunter „Set your session marker“.
  - Das Spiel läuft dabei normal, der Wähler fährt frei herum.
  - Das `saved`-Ereignis legt den Spot fest, kurze Bestätigung (Sound, Ring am Boden), dann beginnt die
    Runde.
  - Abbrechen über das Menü.

### Line Battle

- Der Spot ist der Startpunkt der Line (Marker).
- **Ein Versuch ist eine Line:**
  - Der Versuch endet, sobald die erste Line des Versuchs abgeschlossen ist (der Line-Zähler bucht und fällt
    auf 0). Ihr Wert ist der Versuchswert.
  - Bei einem Sturz zählt die Line bis zum Sturz (wie heute), danach ist der Versuch vorbei.
  - Die Zeit (Standard 60 s, Uhr in der HUD-Spalte) begrenzt den Versuch nur. Läuft sie ab, zählt die
    laufende Line mit dem bis dahin erreichten Wert.
- **Rundenwert** je Spieler: der beste seiner Versuche (Standard 1 Versuch je Runde, einstellbar).
- **Einstellungen:** Zeit, Versuche je Spieler und Runde.

### Spot Battle

- Der Spot ist die Marker-Position mit einem Radius (Standard 6 m, einstellbar 3–15 m), als Ring am Boden
  sichtbar.
- **Ein Versuch ist eine Kombo am Spot:**
  - Die Kombo muss am Spot beginnen: Ihr erster Trick (`trick_started.at` bzw. `trick_landed.started_at`)
    liegt im Radius.
  - Eine Kombo, die außerhalb beginnt, zählt nicht. Der Versuch läuft weiter, bis die Zeit um ist.
  - Gewertet wird die ganze Kette (z. B. Air → Grind → Manual → Flip), also Punkte × Multiplikator des
    Line-Zählers, sobald die Kombo abgeschlossen ist. Danach endet der Versuch sofort.
  - Sturz in der Kombo: Sie zählt bis zum Sturz.
  - Zeitlimit kurz (Standard 20 s), damit man nicht lange zum Spot fährt.
- **Anzeige:**
  - Die Kombo erscheint groß im Stil der Trick-Anzeige des Spiels: Trick-Kette aus `reskate.tricks.feed`,
    darunter die Punkte.
  - Der Ring wird gelb, sobald die Kombo am Spot begonnen hat.
- **Rundenwert** je Spieler: die beste Kombo seiner Versuche (Standard 3 Versuche je Runde, einstellbar).
- **Unterschied zum Line Battle:** Ort (Radius statt beliebig) und Dauer (kurze Kombo statt ganzer Line).
  Die Wertung ist gleich.

### Nach dem Battle

- **Ergebnis-Bildschirm:**
  - „Ari wins“ mit Pinselstrich, Rangliste, Konfetti, Fanfare.
  - Nach 12 s oder mit A verschwindet alles: Das Plugin ist dann unsichtbar und gibt den Controller frei.
- Nur der Select-Doppeltipp bleibt aktiv und öffnet das Menü für ein neues Spiel. Die Ergebnisse lassen sich
  dort unter „Last battle“ noch einmal ansehen.

## Umbenennung in „Couch Contest“

- **Anzeigename:** „Couch Contest“ (im HUD `COUCH CONTEST`, Menü-Titel, Log-Präfix `Couch Contest:`).
- **Paketname:** `CouchContest`. Thunderstore erlaubt nur Buchstaben, Ziffern und `_`.
  - Lokaler Entwicklungsordner: `Mods/CouchContest`, ohne Bindestrich, damit es als lokales Plugin läuft.
  - Installiert über den Mod Manager heißt er `<Owner>-CouchContest`.
- **Projektordner:** `VSCode Projects/Regale` → `VSCode Projects/CouchContest`. Mitziehen:
  - `INDEX.md`, die Projektliste in `CLAUDE.md` (Wurzel), die Projekt-`CLAUDE.md`, `install.sh`.
  - Die Memory-Notiz `reskate-setup.md`, falls Regale dort erwähnt wird.
- **Im Code:**
  - Konsole `contest …` statt `regale …`, Bind „Couch Contest: menu“.
  - Speicher-Schlüssel `couchcontest_config`, alte Einstellungen aus `regale_config` beim ersten Start
    einmal übernehmen.
- **Alten Ordner entfernen:** `Mods/Regale` wird gelöscht. ReSkate sieht ein neues Plugin und fragt einmal
  nach den Rechten. Der Eintrag in `plugin_approvals.json` bleibt als Leiche, das ist unschädlich.

## Architektur

### Dateien im Paket

- `reskate-plugin.json`:
  - Rechte: `overlay`, `events.tricks`, `events.skater`, `marker.read`, `skater.read`, `input`, `input.write`,
    `console`, `storage`, `audio`.
  - `skater.teleport` fällt weg: Der Rücksprung läuft über das Spiel, ein Teleport friert am Drop-in ein, und
    das Recht ist „rot“.
- `manifest.json`: Thunderstore-Format (`name`, `version_number`, `website_url`, `description` bis 250
  Zeichen, `dependencies`, `author`).
- `icon.png` (256 × 256), `README.md` (englisch, für Spieler), `CHANGELOG.md`, `LICENSE`.
- `plugin/` mit Modulen:
  - `main.lua`: lädt Module, verbindet Ereignisse, nichts sonst.
  - `core/state.lua`: Spielzustand und Zustandsmaschine (siehe unten), Reihenfolge, Rundensieger,
    Battle-Ende.
  - `core/attempt.lua`: ein Versuch (Start per A, Rücksprung, GO, Ende) und die Line-Verfolgung.
  - `core/marker.lua`: Marker-Ereignisse, Spot-Position, Rücksprung über `input.write`.
  - `core/input.lua`: Select-Doppeltipp, Tasten-Sperre (`game_buttons` mit laufend erneuerter Pause),
    Tastendruck für das Spiel.
  - `modes/line.lua`, `modes/spot.lua`: je eine Tabelle mit den Regeln.
  - `ui/tokens.lua`: Farben, Schriften, Maße, Pinselstrich, Easing.
  - `ui/hud.lua`: HUD-Spalte unten links, Uhr, Spot-Ring.
  - `ui/cards.lua`: Karte vor dem Versuch, Spot-Wahl, GO, Rundensieg, Ergebnis.
  - `ui/menu.lua`: Menü und Bildschirmtastatur.
  - `audio.lua`, `settings.lua` (Laden/Speichern, Übernahme aus `regale_config`), `console.lua`.
- `sfx/`: WAVs aus `tools/make_sfx.py`, zusätzlich „spot set“, „round won“ und „combo counted“.

### Zustandsmaschine (eine für alle Modi)

- `idle`: unsichtbar, nur der Select-Doppeltipp ist aktiv.
- `menu`: Menü offen (Spiel gesperrt).
- `pick_spot`: ein Spieler setzt den Marker. Das Spiel läuft frei, der HUD-Hinweis sagt, wer wählt.
- `ready`: Karte vor dem Versuch, Spiel gesperrt, A startet.
- `returning`: Das Spiel springt zum Marker. Es wird auf `returned` gewartet, mit Zeitlimit.
- `playing`: Versuch läuft.
- `round_end`: Rundensieger-Karte (3 s). Danach `pick_spot` bzw. `ready` oder `battle_end`.
- `battle_end`: Ergebnis. Nach 12 s oder A geht es zurück zu `idle`.

### Modus-Schnittstelle

Jeder Modus ist eine Tabelle mit diesen Funktionen; der Kern ruft nur sie auf:

- `setup_items()`: zusätzliche Menüpunkte (z. B. Radius, „No repeats“).
- `needs_spot()`: ob es eine `pick_spot`-Phase gibt, und wer wählt (Gewinner, reihum, zufällig).
- `attempt_start(ctx)`, `attempt_tick(ctx, t)`.
- `on_trick(ctx, trick)`, `on_line(ctx, value)`, `on_bail(ctx)`: Ereignisse während eines Versuchs.
  Der Rückgabewert kann den Versuch beenden.
- `attempt_value(ctx)`: was der Versuch wert ist.
- `round_result(ctx)`: Rundensieger.
- `battle_over(ctx)`, `hud_rows(ctx)`: Battle-Ende und die Zeilen der HUD-Spalte (z. B. Rundensiege statt
  Punkte).

### Robustheit (Lehren aus Regale)

- **Keine Teleports:** Rücksprung nur über das Spiel. Kommt `returned` nicht innerhalb von 2 s, startet der
  Versuch trotzdem, mit einem Hinweis.
- **Tastensperre:** `game_buttons`-Pause jeden Tick erneuern. Für das Spiel nur über `input.write` drücken;
  `held` drückt nichts.
- **Levelwechsel** (`level_unloading`): Der Spot wird verworfen, die Runde geht zurück zu `pick_spot`.
- **Online-Session:** Couch Contest ist lokal gedacht. In einer Session mit anderen Spielern wird gewarnt.
  Rücksprung und Marker können dort vom Host gesperrt sein.
- **Abschalten:** Im Menü „Turn off“ gibt das Plugin den Controller komplett frei.
- **Leistung:**
  - Höchstens ca. 60 Zeichenbefehle pro Bild (ohne Konfetti), Schriftgrößen gerundet.
  - Marker-Abfrage alle 100 ms, keine Arbeit in `idle` außer dem Select-Doppeltipp.

## Design

- Gesamtes UI im Stil des sichtbaren skate.-HUDs, wie die jetzige HUD-Spalte:
  - Montserrat ExtraBold, Weiß mit Schatten.
  - Orange `#f88010` für Beschriftungen, Gelb `#f8b800` für den Pinselstrich.
  - Keine Kästen im Spiel.
- **HUD-Spalte unten links:**
  - Modus und Runde (`LINE BATTLE  ROUND 2/5`), Uhr.
  - Spieler mit Gesamtpunkten, der aktive mit Pinselstrich und dem Wert der laufenden Line bzw. Kombo.
- **Spot-Wahl:** großer Hinweis in der Mitte, „Ari picks the spot“, darunter „Hold D-pad up to set your
  session marker“. Danach erscheint der Ring am Boden.
- **Spot Battle:** Der Ring bleibt während der Runde sichtbar. Die gezählte Kombo erscheint groß mit
  Trick-Kette und Punkten (`AIR + 50-50 + MANUAL + KICKFLIP  12,450`) im Stil der Trick-Anzeige des Spiels.
- **Menü:** neu gestaltet nach dem Vorbild der Spielmenüs (Pause-Menü von skate.):
  - Linke Spalte mit großen Einträgen, rechts der gewählte Wert.
  - Erste Ebene: „New battle“ (Modus wählen → Spieler → Regeln → Start), „Last battle“, „Settings“
    (Sound, Turn off), „How to play“ (kurz, drei Zeilen je Modus).
- **Sound:** die dunklen Effekte von heute, dazu drei neue für Spot gesetzt, gezählte Kombo und Rundensieg.

## Umsetzung in Schritten

Jeder Schritt endet mit grüner Simulation, Installation und einem kurzen Test im Spiel.

1. **Umbenennen und aufräumen** – erledigt (2026-12-20):
   - Projekt `VSCode Projects/CouchContest`, Mod `mod/CouchContest` → `Mods/CouchContest`.
   - Konsole `contest`, Bind „Couch Contest: menu“, Speicher-Schlüssel `couchcontest_config` mit Übernahme
     aus `regale_config`.
   - Manifest `CouchContest` 0.2.0, `LICENSE` (MIT), `git init` (Branch `main`, noch kein Commit).
   - Alter Ordner `Mods/Regale` entfernt. Im Spiel geladen als „Plugin CouchContest“.
2. **In Module zerlegen, ohne Verhalten zu ändern** – erledigt (2026-12-20):
   - 13 Dateien: `main`, `ctx`, `settings`, `audio`, `console`, `core/state|marker|game|input`,
     `ui/tokens|hud|cards|menu`. Gemeinsamer Table `C` aus `ctx.lua`.
   - Simulation lädt die Module über `package.path`; 47/47 grün, Ausgabe identisch mit dem Monolithen.
   - Im Spiel geladen, Overlay unverändert. Die Modus-Schnittstelle (`modes/`) kommt mit Schritt 3/4,
     wenn es den ersten echten Modus gibt.
3. **Battle-Rahmen** – erledigt (2026-12-20): Phasen `idle`, `pick`, `ready`, `countdown`, `playing`,
   `round_end`, `over`. Runde 1 wählt ein ausgeloster Spieler, danach der Rundensieger; der Wählende fährt
   zuerst. Start über `saved`. Summenwertung, Gleichstand über gewonnene Runden. Nach dem Ergebnis (12 s
   oder A) unsichtbar, „Last battle“ im Menü. D-pad oben im Versuch gesperrt. Teleport und Recht
   `skater.teleport` entfernt.
4. **Line Battle** – erledigt: eine Line je Versuch (Ende, sobald die Line gebucht ist), Zeit als Grenze.
5. **Spot Battle** – erledigt bis auf die Kombo-Anzeige: Radius (Menü „Spot size“), Ring am Boden aus
   `d:world_line`, Kombo-Start über `trick_started.at` (Ersatz: Position beim Anspringen des Zählers),
   eine Kombo je Versuch, Hinweis „START AT THE SPOT“, eigene Zeit (20 s). Offen: Trick-Kette groß
   anzeigen (`reskate.tricks.feed`), im Spiel prüfen.
6. **Design:** Menü neu, Karten für Spot-Wahl und Rundensieg, neue Sounds, „How to play“.
7. **Veröffentlichung vorbereiten** – GitHub erledigt (öffentlich, englische README, deutsche
   Entwickler-Doku in `docs/`); Thunderstore zurückgestellt:
   - Englische README mit Screenshots, Icon, Changelog.
   - `tools/package.sh` baut die Zip-Datei (Dateien im Wurzelverzeichnis, Prüfung der Manifest-Regeln).
   - Öffentliches GitHub-Repo `CouchContest` (wird `website_url`).
   - Test auf frischer Installation: Ordner `CouchContest-CouchContest`, Rechte-Abfrage im Spiel, beide Modi.
8. **Hochladen:**
   - Auf Thunderstore in der ReSkate-Community, Team `CouchContest`, Kategorie „Plugins“.
   - Danach im Mod Manager prüfen: Installieren, Rechte-Abfrage, Update.

## Tests

- **Simulation** (`test/sim.lua`, ein Szenario-Block je Modus):
  - **Line Battle:** zwei Spieler, drei Runden. Rundensieger wählt den Spot, Runde startet erst mit `saved`,
    Versuch endet mit der ersten gebuchten Line, Summenwertung, Battle-Ende → `idle` ohne Zeichnen.
  - **Spot Battle:** Kombo, die außerhalb des Radius beginnt, zählt nicht. Die erste Kombo, die im Radius
    beginnt, beendet den Versuch mit Punkten × Multiplikator. Beste Kombo je Spieler.
  - **Robustheit:** Levelwechsel während `pick_spot` und `playing`, Abschalten mitten im Versuch,
    `returned` bleibt aus.
- **Im Spiel** (Checkliste in `test/INGAME.md`):
  - Rücksprung an einer Drop-in-Kante, Spot am Boden sichtbar, Trickname korrekt.
  - Uhr, Sounds, Leistung (Log-Zeile `FPS`).
  - Nach dem Battle ist nichts mehr im HUD und alle Tasten gehen.

## Offene Punkte

- GitHub: unter deinem Account oder einer Organisation `CouchContest`? Repo anlegen, erster Commit und Push
  erst nach deinem OK.
- Im Spiel prüfen, ob `trick_started` für jeden ersten Trick einer Kette kommt (auch Grind, Manual). Sonst
  dient `trick_landed.started_at` als Ersatz für „Kombo beginnt am Spot“.
