-- Couch Contest – Spielzustand G und kleine Helfer (Zeit, Zahlen, Phase).
local C = require("ctx")

---------------------------------------------------------------------------------------------------
-- Spielzustand
---------------------------------------------------------------------------------------------------
-- phase: "setup"     noch nicht gestartet
--        "ready"     Karte "wer ist dran", wartet auf A (Spiel bekommt keine Eingaben)
--        "countdown" kurze Pause nach A, damit ein Teleport ankommt, dann "Go"
--        "playing"   ein Versuch läuft
--        "over"      Ergebnis
local G = {
    phase = "setup",
    round = 1,
    current = 1,
    attempt = 1,       -- Versuch des Spielers in dieser Runde
    slot = 0,          -- Platz in der Reihenfolge der Runde (0 = Startspieler)
    starter = 1,       -- wer diese Runde beginnt (zufällig gezogen)
    next_player = 1, next_round = 1, next_attempt = 1, next_slot = 0, next_starter = 1,
    shuffle = false,   -- Karte zeigt die Auslosung des Startspielers
    shuffle_sounded = false,
    inject_at = nil,   -- ab wann das Plugin für das Spiel kurz D-pad oben drückt (zum Marker springen)
    last_pause_at = -1e9, -- letzter Aufruf von game_buttons mit pause (Spiel ignoriert danach 0,5 s alles)
    await_return = false, -- wartet auf das "returned" des Spiels vor "Go"
    last_player = 1,   -- wer den letzten Versuch hatte (für die Karte)
    scores = {},       -- scores[spieler][runde] = beste Line aus seinen Versuchen dieser Runde
    attempt_best = 0,  -- beste Line im laufenden Versuch
    -- Line-Verfolgung
    line_peak = 0,     -- höchster Wert der laufenden Line
    line_live = false, -- eine Line läuft gerade (HUD-Wert > 0)
    line_lost = false, -- die laufende Line ist durch einen Sturz verloren
    wait_zero = false, -- erst zählen, wenn das HUD wieder 0 zeigt
    live_value = 0,    -- aktueller HUD-Wert (zur Anzeige)
    -- Board-Zustand
    rode = false,      -- war in diesem Versuch schon auf dem Board (erst dann zählt Absteigen)
    off_since = nil,   -- seit wann der Skater nicht auf dem Board ist
    -- Ablauf
    phase_at = 0,      -- wann die aktuelle Phase begann (ms)
    reason = "",       -- warum der letzte Versuch endete: start, bail, off, marker, time, skip, resume
    last_value = 0,    -- Line-Wert des gerade beendeten Versuchs
    new_best = false,  -- der Versuch hat den Rundenbestwert des Spielers verbessert
    waiting_bail = false,
    bail_up_at = nil,  -- wann der Skater nach dem Sturz wieder stand (bail_end)
    attempt_end = nil, -- Zeitpunkt, an dem die Zeit des Versuchs abläuft
    last_tick_s = nil, -- zuletzt angesagte Restsekunde (Ticken)
    score_ok = false,  -- liefert reskate.score.current überhaupt Werte?
    home = nil,        -- Startpunkt {position, heading}: Session-Marker bzw. Stelle beim Start
    home_capture_at = nil,
    fx = {},           -- Effekt-Startzeiten: bail, time, best, win, go, note
    note = nil,        -- kurzer Hinweis ("Couch Contest off")
}

local READY_MIN_MS = 900       -- so lange steht die Karte mindestens, bevor A zählt
local BAIL_WAIT_MS = 5000      -- spätestens dann zählt A auch ohne bail_end
local GO_DELAY_MS = 350        -- nach A bis "Go" (Rücksprung ankommen lassen)
local RETURN_WAIT_MS = 2200    -- so lange höchstens auf den Rücksprung zum Marker warten
local INJECT_MS = 150          -- D-pad oben so kurz tippen (lang halten setzt einen neuen Marker)
local PAUSE_MS = 600           -- game_buttons(pause) sperrt alle Eingaben 0,5 s: so lange vorher warten
local SHUFFLE_MS = 750         -- Auslosung des Startspielers auf der Karte
local OFF_BOARD_MS = 400       -- so lange vom Board = Versuch vorbei
local HOME_NEAR_M = 4          -- näher dran: kein Teleport nötig
local HOME_FAR_M = 400         -- weiter weg: anderer Level, Startpunkt neu setzen

local function now() return reskate.time.now() end

local function fmt(n)
    n = math.floor((n or 0) + 0.5)
    local s = tostring(n)
    -- Tausendertrennzeichen (englisch): 12345 -> 12,345
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if out:sub(1, 1) == "," then out = out:sub(2) end
    return out
end

local function total_of(p)
    local sum = 0
    local row = G.scores[p]
    if row then
        for _, v in pairs(row) do sum = sum + v end
    end
    return sum
end

local function reset_line()
    G.line_peak, G.line_live, G.line_lost = 0, false, false
end

local function set_phase(ph)
    G.phase, G.phase_at = ph, now()
end

local function running()
    return G.phase == "ready" or G.phase == "countdown" or G.phase == "playing"
end

C.BAIL_WAIT_MS = BAIL_WAIT_MS
C.G = G
C.GO_DELAY_MS = GO_DELAY_MS
C.HOME_FAR_M = HOME_FAR_M
C.HOME_NEAR_M = HOME_NEAR_M
C.INJECT_MS = INJECT_MS
C.OFF_BOARD_MS = OFF_BOARD_MS
C.PAUSE_MS = PAUSE_MS
C.READY_MIN_MS = READY_MIN_MS
C.RETURN_WAIT_MS = RETURN_WAIT_MS
C.SHUFFLE_MS = SHUFFLE_MS
C.fmt = fmt
C.now = now
C.reset_line = reset_line
C.running = running
C.set_phase = set_phase
C.total_of = total_of
