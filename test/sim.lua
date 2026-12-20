-- Simulation des Plugins mit einer nachgebauten reskate-API (läuft mit normalem Lua 5.4+).
-- Aufruf: lua test/sim.lua   (aus dem Projektordner)
local T, handlers, store, binds, cmds = 0, {}, {}, {}, {}
local hud = {line = 0, multiplier = 1}
local padbits, gb = 0, {hidden = 0, held = 0}
local marker_queue = {}
teleports, sounds, injects = 0, {}, 0
last_pause, pause_calls, inject_gap = -1e9, 0, nil
-- Zufall steuerbar: pick = "low" (immer der kleinste Wert) oder "high"
pick = "low"
local rnd = math.random
math.random = function(a, b) if a then return pick == "low" and a or (b or a) end return rnd() end
math.randomseed = function() end
skpos, skst = {x = 1, y = 2, z = 3}, "riding"
math.clamp = function(v, a, b) return math.max(a, math.min(b, v)) end
vector = {create = function(x, y, z) return {x = x, y = y, z = z} end}
table.clone = function(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end
reskate = {
  on = function(e, f) handlers[e] = handlers[e] or {}; table.insert(handlers[e], f) end,
  log = function() end,
  time = {now = function() return T end},
  storage = {get = function(k) return store[k] end, set = function(k, v) store[k] = v end},
  ui = {toast = function(m) print("  [toast] " .. m) end},
  -- wie ReSkate: line ist schon mit dem Multiplikator verrechnet
  score = {current = function() return {line = hud.line, multiplier = hud.multiplier, in_trick = hud.in_trick or false,
    timer = hud.timer or 0} end},
  -- Gelände: Treppe bei x 8..11 (oben 1 m hoch, |z| <= 3), sonst flach auf 0
  world = {raycast = function(a, b)
    raycasts = (raycasts or 0) + 1
    local g = (a.x >= 8 and a.x < 11 and math.abs(a.z) <= 3) and 1 or 0
    if g <= a.y and g >= b.y then return {x = a.x, y = g, z = a.z} end
    return nil
  end},
  marker = {events = function() local q = marker_queue; marker_queue = {}; return q, false end},
  input = {bind = function(a, k) binds[a] = k; return true end,
    pad_bits = function() return padbits end,
    write = function(p)
      local up = p and p.buttons and p.buttons.up or false
      if up and not written_up then injects = injects + 1; inject_gap = T - last_pause end
      written_up = up
      written = p and p.buttons or nil
      return true
    end,
    game_buttons = function(h, held, pause)
      if pause then last_pause = T; pause_calls = pause_calls + 1 end
      gb.hidden, gb.held, gb.pause = h, held, pause end},
  skater = {get = function() return {position = skpos, heading = 0.5} end,
    state = function() return skst end,
    teleport = function(pos) teleports = teleports + 1; return true end},
  audio = {play = function(path) table.insert(sounds, path); return 1 end, preload = function() return true end,
    play_ui = function(n) table.insert(sounds, "ui:" .. n); return true end},
  console = {command = function(n, h, f) cmds[n] = f end, print = function(m) print("  [console] " .. m) end},
}
local function fire(e, ...) for _, f in ipairs(handlers[e] or {}) do f(...) end end
local function tick(ms) local s = 0; while s < ms do T = T + 16; s = s + 16; fire("tick", 16) end end
local drawn = 0
local d = {size = function() return {x = 2560, y = 1440} end,
  text = function() drawn = drawn + 1 end, rect = function() end,
  poly = function(_, pts) assert(#pts >= 3 and #pts <= 64) end,
  world_line = function() rings = (rings or 0) + 1 end,
  gradient = function(_, a, b, cols) assert(#cols == 4) end, world_text = function() drawn = drawn + 1 end,
  measure = function(_, s, st) return {x = #s * st.size * 0.6, y = st.size} end}

local G, CFG, MENU
CONTEST_EXPOSE = function(g, c, m) G, CFG, MENU = g, c, m end
local MAIN = arg[1] or "mod/CouchContest/plugin/main.lua"
-- Module (require("core/game") usw.) liegen neben main.lua, wie ReSkate sie auflöst
package.path = (MAIN:match("^(.*)/[^/]*$") or ".") .. "/?.lua;" .. package.path
dofile(MAIN)
local function check(cond, msg) print((cond and "OK   " or "FAIL ") .. msg); if not cond then FAILED = true end end

local function press(bit) padbits = bit; tick(32); padbits = 0; tick(32) end
local function heard(s) for _, v in ipairs(sounds) do if v == s then return true end end return false end
-- A auf der Karte, dann Countdown abwarten
local function go()
  for i = 1, 20 do tick(50); fire("draw", d) end
  press(0x1000)
  for i = 1, 44 do tick(50); fire("draw", d) end
end
-- Session-Marker setzen (Spiel meldet "saved")
local function set_marker() table.insert(marker_queue, "saved"); tick(150) end
-- Line fahren und buchen lassen
local function land(v, mult) hud.line, hud.multiplier = v, mult or 1; tick(300); hud.line, hud.multiplier = 0, 1; tick(100) end
local function bail() fire("line_broken", {reason = "wipeout"}); fire("bail", {count = 1}); hud.line = 0; tick(300); fire("bail_end") end
local function draws(n) local b = drawn; for i = 1, n do fire("draw", d); tick(16) end; return drawn - b end


-- Ruhezustand: nichts im HUD (nur der Lade-Hinweis in den ersten Sekunden)
tick(7000)
check(G.phase == "idle" and draws(5) == 0, "ohne Battle: HUD frei")

---------------------------------------------------------------------------------------------------
-- Line Battle: 2 Spieler, 2 Runden, 1 Versuch, ohne Zeit
---------------------------------------------------------------------------------------------------
cmds.contest({"names", "Ari", "Max"})
CFG.mode, CFG.attempts, CFG.time = "line", 1, 0
cmds.contest({"start", "2", "2"})
check(G.phase == "pick" and G.picker == 1, "Battle beginnt mit der Spot-Wahl (ausgelost: Ari)")
tick(200)
check(gb.hidden == 0x20 and not gb.pause, "Spot-Wahl: Spiel frei (nur Select abgefangen)")
check(draws(5) > 0, "Spot-Wahl wird angezeigt")
tick(3000)
check(G.phase == "pick", "ohne Marker beginnt die Runde nicht")
skpos = {x = 10, y = 0, z = 10}
set_marker()
check(G.phase == "ready" and G.spot and G.spot.x == 10 and G.next_player == 1 and G.reason == "spot",
  "Marker gesetzt: Spot steht, Ari (der Wählende) fährt zuerst")
local inj = injects
go()
check(G.phase == "playing" and injects == inj, "Go: am Spot kein Rücksprung nötig")
check(gb.hidden == 0x21, "im Versuch ist D-pad oben gesperrt (Marker geschützt)")
land(1000, 2)
check(G.phase == "ready" and G.reason == "landed" and G.scores[1][1] == 1000 and G.next_player == 2,
  "Line Battle: eine Line = ein Versuch (1000 inkl. x2, nicht doppelt verrechnet), dann Max")
skpos = {x = 60, y = 0, z = 10}
go()
check(injects == inj + 1 and inject_gap and inject_gap >= 500, "Max: Spiel springt per D-pad oben zum Marker, nach der Eingabesperre")
skpos = {x = 10, y = 0, z = 10}
hud.line = 2000; tick(200); bail()
check(G.phase == "round_end" and G.scores[2][1] == 2000 and G.round_winner == 2,
  "Sturz: Line zählt bis zum Sturz (2000), Max gewinnt Runde 1")
check(heard("sfx/bail.wav"), "Sturz-Sound")
check(draws(5) > 0, "Rundensieger wird angezeigt")
tick(3600)
check(G.phase == "pick" and G.picker == 2 and G.round == 2 and G.spot == nil, "Rundensieger Max wählt den nächsten Spot")
set_marker()
check(G.next_player == 2, "Max fährt Runde 2 zuerst")
go(); land(300)
go(); land(300)
check(G.phase == "over" and G.round_winner == 2 and heard("sfx/win.wav"),
  "Gleichstand 300:300 – wer zuerst da war (Max) gewinnt die Runde; Battle vorbei")
check(G.scores[1][2] == 300, "Runde 2 gewertet")
for i = 1, 30 do T = T + 100; fire("draw", d) end
tick(12100)
check(G.phase == "idle" and draws(5) == 0, "nach dem Ergebnis verschwindet alles aus dem HUD")
check(G.battle_done, "letztes Battle bleibt zum Ansehen")

---------------------------------------------------------------------------------------------------
-- Spot Battle: Wählender setzt Startpunkt und legt den Spot mit seiner nächsten Kombo vor
---------------------------------------------------------------------------------------------------
local function P3(x, y, z) return {x = x, y = y, z = z} end
CFG.mode, CFG.attempts, CFG.spot_time = "spot", 1, 20
pick = "low"
cmds.contest({"start", "2", "1"})
skpos = P3(0, 0, 0); set_marker()
check(G.phase == "ready" and G.setting and G.reason == "start_set" and G.next_player == 1,
  "Startpunkt gesetzt: Ari muss den Spot vorlegen")
go()
bail()
check(G.phase == "ready" and G.reason == "set_failed" and G.next_player == 1 and G.scores[1][1] == nil,
  "Vorlegen gestürzt: ohne Wertung noch einmal")
go()
-- Trick abspielen: Start bei a, Landung bei b (Körpermitte, 0,9 m über dem Boden), Zähler danach v
local function trick(a, b, v, mult, name, state)
  skpos = a; hud.in_trick = true; skst = state or "air"; fire("trick_started", {at = a}); tick(100)
  skpos = P3((a.x + b.x) / 2, math.max(a.y, b.y) + 0.6, (a.z + b.z) / 2); tick(100)
  skpos = b; hud.in_trick = false; skst = "riding"; hud.line, hud.multiplier = v, mult or 1
  fire("trick_landed", {name = name or "Kickflip", started_at = a, landed_at = b}); tick(50)
end
-- Ari: erst ein kleiner Ollie auf flachem Boden (Anfahrt), dann Kickflip die Treppe runter
trick(P3(3, 0.9, 0), P3(5, 0.9, 0), 300, 1, "Ollie"); tick(900)
check(G.phase == "playing" and G.setting and not G.spot_path, "kleiner Ollie auf flachem Boden: nur Anfahrt, kein Spot")
trick(P3(10, 1.9, 0), P3(12, 0.9, 0), 1800, 2, "Kickflip")
check(G.phase == "playing", "direkt nach der Landung noch nicht gesetzt (Sturz abwarten)")
tick(200); skpos = P3(25, 0.9, 0); tick(600)
check(G.phase == "ready" and G.reason == "set" and G.scores[1][1] == 1800 and G.next_player == 2,
  "Treppe runter gestanden: Spot sofort gesetzt, zählt als Aris Versuch (1800)")
hud.line, hud.multiplier = 0, 1; tick(100)
local minx, maxx = 99, 0
for _, p in ipairs(G.spot_path or {}) do minx = math.min(minx, p.x); maxx = math.max(maxx, p.x) end
check(G.spot_path and #G.spot_path >= 2 and minx >= 5 and maxx <= 12 and G.spot_tricks and G.spot_tricks[#G.spot_tricks] == "Kickflip",
  "Spot = nur der Treppen-Trick (ohne Anfahrt und Wegfahren) -> " .. minx .. ".." .. maxx)
local top = false
for _, g in ipairs(G.spot_ground or {}) do if g.y == 1 then top = true end end
check(G.spot_ground and #G.spot_ground == #G.spot_path and top, "Hindernis per Raycast unter der Bahn gefunden")
go()
rings = 0; draws(3)
check(rings > 0, "Spot wird auf dem Hindernis markiert")
-- Max: kleiner Ollie abseits = Anfahrt, kein "daneben"
G.fx.miss = nil
trick(P3(30, 0.9, 0), P3(32, 0.9, 0), 400, 1, "Ollie"); tick(800)
check(G.phase == "playing" and G.attempt_best == 0 and not G.fx.miss, "kleiner Ollie abseits: Anfahrt, weiterfahren")
-- Max: Grind abseits = Spot, aber der falsche
trick(P3(40, 1.5, 0), P3(44, 0.9, 0), 900, 1, "50-50", "grinding"); tick(800)
check(G.phase == "playing" and G.attempt_best == 0 and G.fx.miss, "Grind abseits: daneben, zählt nicht")
-- Max: Trick über dieselbe Treppe (seitlich versetzt), mit Multiplikator
trick(P3(10.5, 1.9, 1.5), P3(12.5, 0.9, 1.5), 2100, 3, "Heelflip")
tick(800)
check(G.phase == "over" and G.scores[2][1] == 2100, "Treppe gestanden am Spot: 2100 (inkl. x3), Max gewinnt")
hud.line, hud.multiplier = 0, 1; tick(100)
press(0x1000); tick(1600); press(0x1000)
check(G.phase == "idle", "A schließt das Ergebnis")

---------------------------------------------------------------------------------------------------
-- Zeitlimit: laufende Line zählt beim Zeitende
---------------------------------------------------------------------------------------------------
CFG.mode, CFG.time, CFG.attempts = "line", 30, 2
cmds.contest({"start", "1", "1"})
skpos = {x = 1, y = 2, z = 3}; set_marker(); go()
hud.line = 1200; skpos = {x = 30, y = 2, z = 3}; tick(1000)
for i = 1, 30 do fire("draw", d); tick(16) end
inj = injects
tick(30000)
check(G.phase == "ready" and G.reason == "time" and G.scores[1][1] == 1200 and injects == inj + 1,
  "Zeit abgelaufen: laufende Line zählt (1200), Spiel springt zum Marker")
check(heard("sfx/timeup.wav") and heard("sfx/tick.wav") and heard("sfx/go.wav"), "Zeitende-, Tick- und Go-Sound")
hud.line = 0; tick(100)
-- Zu Fuß starten: Absteigen zählt erst, wenn man gefahren ist
skpos = {x = 1, y = 2, z = 3}
skst = "off_board"; go(); tick(1000)
check(G.phase == "playing", "zu Fuß gestartet: läuft weiter")
skst = "riding"; tick(100); skst = "off_board"; tick(600)
check(G.phase == "over" and G.reason == "off" and heard("sfx/bail.wav"), "aufgestiegen und wieder abgestiegen beendet den Versuch")
skst = "riding"
cmds.contest({"reset"}); tick(100)

---------------------------------------------------------------------------------------------------
-- Levelwechsel: Spot verworfen, die Runde wählt neu
---------------------------------------------------------------------------------------------------
CFG.time = 0
cmds.contest({"start", "2", "2"}); set_marker()
check(G.phase == "ready" and G.spot, "Spot gesetzt")
fire("level_unloading")
check(G.phase == "pick" and G.spot == nil and G.home == nil and G.reason == "level", "Levelwechsel: Spot verworfen, neu wählen")
cmds.contest({"reset"}); tick(100)
check(G.phase == "idle" and draws(3) == 0, "Battle beenden: HUD frei")

---------------------------------------------------------------------------------------------------
-- Couch Contest aus und an
---------------------------------------------------------------------------------------------------
cmds.contest({"start", "2", "1"}); set_marker(); go()
cmds.contest({"off"}); tick(100)
check(not CFG.enabled and gb.hidden == 0x20 and gb.held == 0, "aus: Spiel bekommt alles außer Select (Doppeltipp)")
local before = drawn; fire("draw", d); T = T + 3000; fire("draw", d)
check(drawn - before <= 1, "aus: kein Overlay")
padbits = 0x20; tick(64); padbits = 0; tick(64); padbits = 0x20; tick(64); padbits = 0; tick(200)
check(CFG.enabled and not MENU.open and G.phase == "ready", "Select-Doppeltipp schaltet wieder an, der Versuch beginnt neu")
cmds.contest({"reset"}); tick(400)

---------------------------------------------------------------------------------------------------
-- Controller: Select kurz = an das Spiel weitergeben, lang = Replay-Editor, doppelt = Menü
---------------------------------------------------------------------------------------------------
tick(100)
check(gb.hidden == 0x20 and gb.held == 0, "Select ist dem Spiel weggenommen")
padbits = 0x20; tick(100); padbits = 0; tick(32)
check(written == nil, "einzelner Tipp wird kurz zurückgehalten (Doppeltipp-Fenster)")
tick(320)
check(written and written.back and gb.hidden == 0, "danach drückt das Plugin Select für das Spiel (Karte)")
tick(300)
check(written == nil and gb.hidden == 0x20 and not MENU.open, "Tipp endet, kein Menü")
padbits = 0x20; tick(400)
check(gb.hidden == 0 and written == nil and not MENU.open, "Select halten geht ans Spiel durch (Replay-Editor)")
padbits = 0; tick(50)
check(gb.hidden == 0x20, "Loslassen beendet das Halten")
tick(500)
padbits = 0x20; tick(64); padbits = 0; tick(64); padbits = 0x20; tick(64)
check(MENU.open and gb.hidden == 0xF32F and gb.held == 0, "Doppeltipp öffnet Menü, Spiel bekommt nichts")
padbits = 0; tick(50)
CFG.mode = "line"
press(0x8)                                -- rechts auf "Start battle": startet nichts
check(G.phase == "idle", "Start battle nur mit A")
press(0x2); press(0x8)                    -- Mode: Line -> Spot
check(CFG.mode == "spot", "Modus im Menü umgeschaltet")
press(0x8); check(CFG.mode == "line", "und zurück")
press(0x2); press(0x2); press(0x2); press(0x2)  -- runter zu Spieler 1 (Überschriften übersprungen)
press(0x1000)                             -- A: Tastatur
check(MENU.kb ~= nil, "Bildschirmtastatur offen")
press(0x1000); press(0x8); press(0x1000)  -- A, rechts, A -> "Ab"
press(0x10)                               -- Start: fertig
check(CFG.names[1] == "Ab", "Name per Controller gesetzt -> " .. tostring(CFG.names[1]))
local np = CFG.players
press(0x2); press(0x2)                    -- Spieler 2, "+ Add player"
press(0x1000)
check(CFG.players == np + 1 and MENU.kb and MENU.kb.player == np + 1, "+ Add player: neuer Spieler, Tastatur offen")
press(0x2000)
press(0x1)                                -- hoch zum neuen Spieler
press(0x4000)                             -- X: entfernen
check(CFG.players == np, "X entfernt den Spieler")
MENU.focus = 6                            -- Time (Start, Battle, Mode, Rounds, Attempts, Time)
CFG.time = 60
local t0 = CFG.time
press(0x8); press(0x8)
check(CFG.time == math.min(300, t0 + 10), "Zeit in 5-s-Schritten -> " .. CFG.time)
CFG.time = 300; press(0x8)
check(CFG.time == 300, "höchstens 5 min")
for i = 1, 40 do fire("draw", d) end      -- Menü zeichnen (mit Scrollen)
local before_help = MENU.focus
for i = 1, 30 do press(0x2) end           -- ganz nach unten (läuft im Kreis)
MENU.focus = 1; press(0x1); press(0x1)   -- von oben nach oben: Turn off, darüber How to play
press(0x1000)
check(MENU.help, "How to play öffnet")
for i = 1, 5 do fire("draw", d) end
press(0x2000)
check(not MENU.help and MENU.open, "B schließt How to play, Menü bleibt offen")
press(0x20)                               -- Select: Menü zu
check(not MENU.open, "Select schließt Menü")
tick(400)
check(gb.hidden == 0x20, "nach dem Schließen wieder nur Select versteckt")
cmds.contest({"status"})

if FAILED then os.exit(1) end
