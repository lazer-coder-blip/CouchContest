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
  score = {current = function() return {line = hud.line, multiplier = hud.multiplier} end},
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

cmds.contest({"names", "Ari", "Max"})
CFG.attempts, CFG.time = 1, 0
cmds.contest({"start", "2", "2"})
check(G.phase == "ready", "Spiel wartet auf A")
local pc = pause_calls; tick(1600)
check(pause_calls - pc >= 90, "Karte erneuert die Eingabesperre jeden Tick")
tick(3000)
check(G.phase == "ready", "ohne A geht es nicht los")
go()
check(G.phase == "playing" and teleports == 0, "A + Go: Versuch läuft, am Startpunkt kein Teleport")
check(gb.hidden == 0x20 and gb.held == 0 and gb.pause == false, "nach Go: Tasten und Sticks wieder frei")
-- Ari: Line 1 = 500 x2 läuft aus (1000), Line 2 = 300 (läuft noch) -> Marker
hud.line, hud.multiplier = 500, 2; tick(500); hud.line, hud.multiplier = 0, 1; tick(100)
hud.line = 300; tick(300)
table.insert(marker_queue, "returned"); tick(150)
hud.line = 0; go()
-- Max: Line 800 x1, dann Sturz mitten in einer 2000er-Line
hud.line = 800; tick(300); hud.line = 0; tick(100)
hud.line = 2000; tick(200)
fire("line_broken", {reason = "wipeout"}); fire("bail", {count = 1}); hud.line = 0
check(heard("sfx/bail.wav"), "Sturz-Sound")
tick(1500); press(0x1000)
check(G.phase == "ready", "A zählt erst, wenn der Skater nach dem Sturz wieder steht")
fire("bail_end"); go()
-- Runde 2, Ari: Sturz ohne Punkte
fire("bail", {count = 1}); tick(500); fire("bail_end"); go()
-- Runde 2, Max: 5000 x3 läuft aus, dann Marker
hud.line, hud.multiplier = 5000, 3; tick(300); hud.line, hud.multiplier = 0, 1; tick(100)
table.insert(marker_queue, "returned"); tick(150)
fire("draw", d)
cmds.contest({"status"})
check(drawn > 0, "Overlay zeichnet")
check(G.scores[1][1] == 1000, "R1 Ari: beste Line 1000 (500x2 schlägt laufende 300) -> " .. tostring(G.scores[1][1]))
check(G.scores[2][1] == 2000, "R1 Max: gestürzte 2000er zählt bis zum Sturz -> " .. tostring(G.scores[2][1]))
check(G.scores[1][2] == 0, "R2 Ari: Sturz ohne Punkte = 0 -> " .. tostring(G.scores[1][2]))
check(G.scores[2][2] == 15000, "R2 Max: 5000x3 = 15000 -> " .. tostring(G.scores[2][2]))
check(G.phase == "over" and heard("sfx/win.wav"), "Spiel nach 2 Runden vorbei, Sieg-Sound")
for i = 1, 30 do T = T + 100; fire("draw", d) end   -- Konfetti und Rangliste zeichnen

-- Versuche und Zeit: 2 Spieler, 1 Runde, 2 Versuche, 30 s; nach jedem Versuch wechselt der Spieler
CFG.attempts, CFG.time = 2, 30
cmds.contest({"start", "2", "1"}); go()
check(G.current == 1 and G.attempt == 1, "Ari, Versuch 1")
hud.line = 700; tick(300); hud.line = 0; tick(100)
fire("bail", {count = 1}); tick(300); fire("bail_end")
check(G.phase == "ready" and G.next_player == 2 and G.next_attempt == 1, "nach dem Versuch ist Max dran (Versuch 1)")
skpos = {x = 60, y = 2, z = 3}
local inj = injects
go()
check(G.current == 2 and injects == inj + 1 and teleports == 0, "Max startet am Marker (Spiel springt per D-pad oben, kein Teleport)")
check(inject_gap and inject_gap >= 500, "D-pad oben erst nach Ablauf der 0,5-s-Eingabesperre -> " .. tostring(inject_gap) .. " ms")
skst = "off_board"; tick(200)
check(G.phase == "playing", "kurz vom Board zählt noch nicht")
tick(400)
check(G.phase == "ready" and G.reason == "off" and G.next_player == 1 and G.next_attempt == 2,
  "vom Board = wie Sturz, dann Ari mit Versuch 2")
check(heard("sfx/bail.wav"), "Sturz-Sound beim Absteigen")
skst = "riding"; skpos = {x = 1, y = 2, z = 3}
inj = injects
go()
check(injects == inj, "am Startpunkt kein unnötiger Rücksprung")
hud.line = 1200; skpos = {x = 30, y = 2, z = 3}; tick(1000)
for i = 1, 30 do fire("draw", d); tick(16) end
tick(30000)
check(G.phase == "ready" and G.reason == "time" and injects == inj + 1, "Zeit abgelaufen: Spiel springt zum Marker")
check(heard("sfx/timeup.wav") and heard("sfx/tick.wav") and heard("sfx/go.wav"), "Zeitende-, Tick- und Go-Sound")
check(G.scores[1][1] == 1200 and G.new_best, "Aris Runde: beste aus 2 Versuchen = 1200, neuer Bestwert -> " .. tostring(G.scores[1][1]))
hud.line = 0; tick(100)
go(); table.insert(marker_queue, "returned"); tick(150)
check(G.phase == "over" and G.scores[2][1] == 0, "Max Versuch 2 per Marker beendet, Spiel vorbei")

-- Rücksprung per Teleport (Einstellung) und zufälliger Startspieler
CFG.reset = "teleport"; CFG.attempts = 1
pick = "high"
cmds.contest({"start", "3", "2"})
check(G.next_player == 3, "Startspieler gezogen (Zufall = höchster Wert) -> " .. G.next_player)
go(); check(G.current == 3, "Spieler 3 beginnt")
fire("bail", {count = 1}); tick(300); fire("bail_end")
check(G.next_player == 1, "danach reihum: Spieler 1")
go(); fire("bail", {count = 1}); tick(300); fire("bail_end"); go()
fire("bail", {count = 1}); tick(300); fire("bail_end")
check(G.next_round == 2 and G.next_player ~= 2 and G.shuffle, "neue Runde: neu gezogen, nicht der letzte Spieler -> " .. G.next_player)
skpos = {x = 90, y = 2, z = 3}
local tp = teleports
go()
check(teleports == tp + 1, "Einstellung Teleport: Skater wird gesetzt")
skpos = {x = 1, y = 2, z = 3}; CFG.reset = "marker"; pick = "low"
cmds.contest({"reset"}); tick(100)

-- Zu Fuß starten: Absteigen zählt erst, wenn man gefahren ist
CFG.attempts, CFG.time = 1, 0
cmds.contest({"start", "1", "1"})
skst = "off_board"; go(); tick(1000)
check(G.phase == "playing", "zu Fuß gestartet: läuft weiter")
skst = "riding"; tick(100); skst = "off_board"; tick(600)
check(G.phase == "over" and G.reason == "off", "aufgestiegen und wieder abgestiegen beendet den Versuch")
skst = "riding"

-- Levelwechsel verwirft den Startpunkt
fire("level_unloading")
check(G.home == nil, "Levelwechsel: Startpunkt verworfen")

-- Couch Contest aus und an
cmds.contest({"start", "2", "1"}); tick(100)
cmds.contest({"off"}); tick(100)
check(not CFG.enabled and gb.hidden == 0x20 and gb.held == 0, "aus: Spiel bekommt alles außer Select (Doppeltipp)")
local before = drawn; fire("draw", d); T = T + 3000; fire("draw", d)
check(drawn - before <= 1, "aus: kein Overlay")
padbits = 0x20; tick(64); padbits = 0; tick(64); padbits = 0x20; tick(64); padbits = 0; tick(200)
check(CFG.enabled and not MENU.open, "Select-Doppeltipp schaltet Couch Contest wieder an")
cmds.contest({"reset"}); tick(400)

-- Controller: Select kurz = an das Spiel weitergeben, lang = Menü
cmds.contest({"reset"})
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
press(0x2); press(0x2); press(0x2); press(0x2); press(0x2)  -- runter zu "Player 1"
press(0x1000)                             -- A: Tastatur
check(MENU.kb ~= nil, "Bildschirmtastatur offen")
press(0x1000); press(0x8); press(0x1000)  -- A, rechts, A -> "Ab"
press(0x10)                               -- Start: fertig
check(CFG.names[1] == "Ab", "Name per Controller gesetzt -> " .. tostring(CFG.names[1]))
press(0x20)                               -- Select: Menü zu
check(not MENU.open, "Select schließt Menü")
tick(400)
check(gb.hidden == 0x20, "nach dem Schließen wieder nur Select versteckt")

if FAILED then os.exit(1) end
