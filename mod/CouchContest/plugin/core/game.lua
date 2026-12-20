-- Couch Contest – Spielablauf: Runden, Versuche, Line-Wertung, Spielereignisse.
local C = require("ctx")
local G = C.G
local cfg = C.cfg

---------------------------------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------------------------------
local function enter_ready(reason)
    G.reason = reason
    G.waiting_bail = (reason == "bail")
    G.bail_up_at = nil
    G.attempt_end = nil
    C.set_phase("ready")
end

local function ready_ok()
    if G.phase ~= "ready" then return false end
    local since = C.now() - G.phase_at
    if since < C.READY_MIN_MS then return false end
    if G.waiting_bail and not G.bail_up_at and since < C.BAIL_WAIT_MS then return false end
    return true
end

-- Zufälliger Startspieler, möglichst nicht der, der gerade dran war
local function draw_starter(avoid)
    if cfg.players <= 1 then return 1 end
    if not avoid then return math.random(1, cfg.players) end
    local r = math.random(1, cfg.players - 1)
    if r >= avoid then r = r + 1 end
    return r
end

local function player_at(slot, starter)
    return (starter - 1 + slot) % cfg.players + 1
end

-- Reihenfolge einer Runde: ab dem Startspieler reihum mit Versuch 1, dann alle mit Versuch 2 usw.;
-- danach neue Runde mit neu gezogenem Startspieler.
local function plan_next(slot, r, a, starter, last)
    local ns, nr, na, nst = slot + 1, r, a, starter
    if ns >= cfg.players then ns, na = 0, a + 1 end
    if na > cfg.attempts then na, nr, nst = 1, r + 1, draw_starter(last) end
    G.next_slot, G.next_round, G.next_attempt, G.next_starter = ns, nr, na, nst
    G.next_player = player_at(ns, nst)
    G.shuffle = ns == 0 and na == 1 and cfg.players > 1
    G.shuffle_sounded = false
end

local function start_game()
    G.scores = {}
    for p = 1, cfg.players do G.scores[p] = {} end
    math.randomseed(math.floor(C.now()))
    local starter = draw_starter(nil)
    G.round, G.attempt, G.slot, G.starter, G.current = 1, 1, 0, starter, starter
    G.next_slot, G.next_round, G.next_attempt, G.next_starter, G.next_player = 0, 1, 1, starter, starter
    G.shuffle, G.shuffle_sounded = cfg.players > 1, false
    G.attempt_best, G.last_value = 0, 0
    G.new_best = false
    G.fx = {}
    C.capture_home()
    enter_ready("start")
    if not G.shuffle then C.sfx("ready") end
    reskate.log("Couch Contest: game started")
end

local function take_next()
    G.current, G.round, G.attempt = G.next_player, G.next_round, G.next_attempt
    G.slot, G.starter = G.next_slot, G.next_starter
end

-- A auf der Karte: der nächste Versuch beginnt am Startpunkt.
local function start_countdown()
    take_next()
    G.await_return = C.return_home() and cfg.reset == "marker"
    C.set_phase("countdown")
end

local function begin_attempt()
    C.set_phase("playing")
    G.attempt_best = 0
    G.new_best = false
    C.reset_line()
    G.wait_zero = true
    G.rode, G.off_since = false, nil
    G.attempt_end = cfg.time > 0 and (C.now() + cfg.time * 1000) or nil
    G.last_tick_s = nil
    G.fx.go = C.now()
    C.sfx("go")
    reskate.log(string.format("Couch Contest: round %d, %s, attempt %d", G.round, C.name_of(G.current), G.attempt))
end

local function bank(v)
    if v > G.attempt_best then G.attempt_best = v end
end

-- Den laufenden Versuch abschließen. why: "bail", "off", "marker", "time" oder "skip".
local function end_attempt(why)
    if G.phase ~= "playing" then return end
    -- Eine noch laufende Line zählt, wenn sie nicht durch einen Sturz verloren ist.
    local lost = G.line_lost or ((why == "bail" or why == "off") and not cfg.count_bailed)
    if G.line_live and not lost then bank(G.line_peak) end
    C.reset_line()

    local p, r = G.current, G.round
    G.scores[p] = G.scores[p] or {}
    local old = G.scores[p][r] or 0
    G.scores[p][r] = math.max(old, G.attempt_best)
    G.new_best = old > 0 and G.attempt_best > old
    G.last_value = G.attempt_best
    G.last_player = p
    G.attempt_end = nil

    local t = C.now()
    if why == "bail" or why == "off" then G.fx.bail = t; C.sfx("bail")
    elseif why == "time" then G.fx.time = t; C.sfx("time"); C.return_home() end
    if G.new_best then G.fx.best = t; C.sfx("best") end

    plan_next(G.slot, r, G.attempt, G.starter, p)
    if cfg.rounds > 0 and G.next_round > cfg.rounds then
        G.reason = why
        C.set_phase("over")
        G.fx.win = t
        C.sfx("win")
        reskate.log("Couch Contest: game over")
        return
    end
    enter_ready(why)
end

---------------------------------------------------------------------------------------------------
-- Line-Zähler und Board-Zustand lesen
---------------------------------------------------------------------------------------------------
local function hud_value()
    local ok, s = pcall(reskate.score.current)
    if not ok or type(s) ~= "table" then return 0 end
    G.score_ok = true
    local line = tonumber(s.line) or 0
    local mult = tonumber(s.multiplier) or 1
    if cfg.multiplier and mult > 1 then return line * mult end
    return line
end

local function track_line()
    local v = hud_value()
    G.live_value = v
    if G.phase ~= "playing" then return end
    if G.wait_zero then
        -- Rest einer Line von vorher abwarten
        if v <= 0 then G.wait_zero = false end
        return
    end
    if v > 0 then
        G.line_live = true
        if not G.line_lost and v > G.line_peak then G.line_peak = v end
    elseif G.line_live then
        -- Line ist zu Ende (Timer abgelaufen, Punkte gebucht)
        if not G.line_lost or cfg.count_bailed then bank(G.line_peak) end
        C.reset_line()
    end
end

-- Absteigen vom Board zählt wie ein Sturz, aber erst, wenn man im Versuch schon gefahren ist
-- (man darf zu Fuß starten und aufsteigen).
local ON_BOARD = {riding = true, air = true, grinding = true, planted = true}
local function track_board(t)
    local ok, st = pcall(reskate.skater.state)
    if not ok or type(st) ~= "string" then return end
    if ON_BOARD[st] then
        G.rode, G.off_since = true, nil
    elseif st == "off_board" and G.rode then
        G.off_since = G.off_since or t
        if t - G.off_since >= C.OFF_BOARD_MS then end_attempt("off") end
    else
        G.off_since = nil
    end
end

local function poll_marker()
    local ok, events = pcall(reskate.marker.events)
    if not ok or type(events) ~= "table" then return end
    for _, e in ipairs(events) do
        if e == "saved" then
            C.capture_home()
        elseif e == "returned" then
            G.home_capture_at = C.now() + 400       -- Position erst nach dem Sprung lesen
            if G.await_return or G.phase ~= "playing" then reskate.log("Couch Contest: returned to the marker") end
            G.await_return = false
            if G.phase == "playing" then end_attempt("marker") end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------------------------------------
reskate.on("line_broken", function()
    if not cfg.enabled or G.phase ~= "playing" then return end
    -- Die Line ist weg: ihr Höchstwert zählt (standardmäßig) nicht.
    if cfg.count_bailed then bank(G.line_peak) end
    G.line_lost = true
    G.line_peak = 0
end)

reskate.on("bail", function()
    if cfg.enabled and G.phase == "playing" then end_attempt("bail") end
end)

reskate.on("bail_end", function()
    if G.phase == "ready" and G.waiting_bail then G.bail_up_at = C.now() end
end)

-- Levelwechsel: der alte Startpunkt gilt nicht mehr
reskate.on("level_unloading", function() G.home = nil end)
reskate.on("level_loaded", function() G.home = nil end)

local next_marker_poll = 0
reskate.on("tick", function()
    if not cfg.enabled then return end
    local t = C.now()
    track_line()
    -- Marker nur alle 100 ms abfragen: die Abfrage sperrt einen Mutex im Spiel.
    if t >= next_marker_poll then
        next_marker_poll = t + 100
        poll_marker()
    end
    if G.home_capture_at and t >= G.home_capture_at then
        G.home_capture_at = nil
        C.capture_home()
    end
    if G.phase == "ready" and G.shuffle and not G.shuffle_sounded and t - G.phase_at >= C.SHUFFLE_MS then
        G.shuffle_sounded = true
        C.sfx("ready")
    end
    if G.phase == "countdown" then
        local since = t - G.phase_at
        if since >= C.GO_DELAY_MS and (not G.await_return or since >= C.RETURN_WAIT_MS) then begin_attempt() end
    elseif G.phase == "playing" then
        track_board(t)
        if G.phase == "playing" and G.attempt_end then
            local left = G.attempt_end - t
            if left <= 0 then
                end_attempt("time")
            else
                local s = math.ceil(left / 1000)
                if s <= 5 and s ~= G.last_tick_s then
                    G.last_tick_s = s
                    C.sfx("tick")
                end
            end
        end
    end
end)

C.end_attempt = end_attempt
C.enter_ready = enter_ready
C.ready_ok = ready_ok
C.start_countdown = start_countdown
C.start_game = start_game
C.take_next = take_next
