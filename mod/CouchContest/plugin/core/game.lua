-- Couch Contest – Battle-Ablauf: Spot-Wahl, Runden, Versuche, Wertung, Spielereignisse.
local C = require("ctx")
local G = C.G
local cfg = C.cfg

---------------------------------------------------------------------------------------------------
-- Ablauf eines Battles
---------------------------------------------------------------------------------------------------
-- Runde: Ein Spieler wählt den Spot (Runde 1: ausgelost, danach der Sieger der letzten Runde) und
-- setzt dort den Session-Marker. Dann ist jeder Spieler reihum dran, beginnend mit dem Wählenden,
-- so viele Durchgänge wie Versuche eingestellt sind. Vor jedem Versuch springt das Spiel zum Marker.
-- Rundenwert je Spieler: sein bester Versuch. Rundensieger: höchster Wert (Gleichstand: wer ihn
-- zuerst erreicht hat). Battle-Sieger: höchste Summe der Rundenwerte.
--   Line Battle: Ein Versuch ist eine Line. Er endet, sobald der Line-Zähler sie bucht.
--   Spot Battle: Ein Versuch ist eine Kombo, die am Spot beginnt (erster Trick im Radius). Kombos
--                abseits zählen nicht, der Versuch läuft dann weiter, bis die Zeit um ist.
-- Die Zeit begrenzt jeden Versuch nur. Eine laufende Line zählt beim Zeitende mit ihrem Wert, eine
-- Line mit Sturz zählt bis zum Sturz.

local function enter_ready(reason)
    G.reason = reason
    G.waiting_bail = (reason == "bail")
    G.bail_up_at = nil
    G.attempt_end = nil
    G.shuffle = false
    C.set_phase("ready")
end

local function ready_ok()
    if G.phase ~= "ready" then return false end
    local since = C.now() - G.phase_at
    if since < C.READY_MIN_MS then return false end
    if G.waiting_bail and not G.bail_up_at and since < C.BAIL_WAIT_MS then return false end
    return true
end

-- Zufälliger Spieler
local function draw_player()
    if cfg.players <= 1 then return 1 end
    return math.random(1, cfg.players)
end

local function player_at(slot, starter)
    return (starter - 1 + slot) % cfg.players + 1
end

-- Nächster Versuch der Runde: reihum ab dem Startspieler mit Versuch 1, dann alle mit Versuch 2 usw.
-- Gibt true zurück, wenn die Runde damit vorbei ist.
local function plan_next(slot, a, starter)
    local ns, na = slot + 1, a
    if ns >= cfg.players then ns, na = 0, a + 1 end
    G.next_slot, G.next_attempt, G.next_round, G.next_starter = ns, na, G.round, starter
    G.next_player = player_at(ns, starter)
    return na > cfg.attempts
end

-- Spot-Wahl: p fährt frei herum und setzt den Session-Marker. reason: "start", "round" oder "level".
local function enter_pick(p, reason)
    G.picker, G.spot = p, nil
    G.reason = reason
    G.next_round, G.next_player, G.next_slot, G.next_attempt, G.next_starter = G.round, p, 0, 1, p
    G.attempt_end = nil
    if reason ~= "level" then G.best_at = {} end
    G.shuffle_sounded = false
    C.set_phase("pick")
    if not G.shuffle then C.sfx("ready") end
    reskate.log(string.format("Couch Contest: round %d, %s picks the spot", G.round, C.name_of(p)))
end

-- Marker gesetzt, während jemand wählt: das ist der Spot, die Runde beginnt
local function spot_set()
    local s = C.capture_home()
    if not s then return end
    G.spot = s.position
    G.fx.spot = C.now()
    C.sfx("best")
    reskate.log("Couch Contest: spot set")
    enter_ready("spot")
end

local function start_game()
    G.scores, G.best_at, G.round_wins = {}, {}, {}
    for p = 1, cfg.players do G.scores[p] = {} end
    math.randomseed(math.floor(C.now()))
    G.round, G.attempt, G.slot = 1, 1, 0
    G.attempt_best, G.last_value, G.new_best = 0, 0, false
    G.round_winner, G.battle_done = nil, false
    G.fx = {}
    C.reset_line()
    G.shuffle = cfg.players > 1
    local p = draw_player()
    G.starter, G.current = p, p
    enter_pick(p, "start")
    reskate.log("Couch Contest: " .. C.MODE_NAMES[cfg.mode] .. " started")
end

local function take_next()
    G.current, G.round, G.attempt = G.next_player, G.next_round, G.next_attempt
    G.slot, G.starter = G.next_slot, G.next_starter
end

-- A auf der Karte: das Spiel springt zum Marker, dann "Go".
local function start_countdown()
    take_next()
    G.await_return = C.return_home()
    C.set_phase("countdown")
end

local function begin_attempt()
    C.set_phase("playing")
    G.attempt_best = 0
    G.new_best = false
    C.reset_line()
    G.wait_zero = true
    G.rode, G.off_since = false, nil
    local secs = C.attempt_time()
    G.attempt_end = secs > 0 and (C.now() + secs * 1000) or nil
    G.last_tick_s = nil
    G.fx.go = C.now()
    C.sfx("go")
    reskate.log(string.format("Couch Contest: round %d, %s, attempt %d", G.round, C.name_of(G.current), G.attempt))
end

local function bank(v)
    if v > G.attempt_best then G.attempt_best = v end
end

-- Zählt die laufende Line? Im Spot Battle nur, wenn die Kombo am Spot begann.
local function line_counts()
    return cfg.mode ~= "spot" or G.combo_ok
end

local function game_over()
    C.set_phase("over")
    G.battle_done = true
    G.fx.win = C.now()
    C.sfx("win")
    reskate.log("Couch Contest: battle over")
end

-- Runde auswerten: Sieger zeigen, danach wählt er den nächsten Spot (oder das Battle ist vorbei)
local function finish_round()
    local r = G.round
    local winner, best, at = nil, 0, math.huge
    for p = 1, cfg.players do
        local v = (G.scores[p] and G.scores[p][r]) or 0
        local when = G.best_at[p] or math.huge
        if v > best or (v == best and v > 0 and when < at) then winner, best, at = p, v, when end
    end
    G.round_winner, G.round_value = winner or G.picker, best
    if winner then G.round_wins[winner] = (G.round_wins[winner] or 0) + 1 end
    if cfg.rounds > 0 and r >= cfg.rounds then game_over(); return end
    C.set_phase("round_end")
    G.fx.round = C.now()
    reskate.log(string.format("Couch Contest: round %d won by %s (%s)", r, C.name_of(G.round_winner), C.fmt(best)))
end

-- Den laufenden Versuch abschließen.
-- why: "landed", "broken", "bail", "off", "marker", "time" oder "skip".
local function end_attempt(why)
    if G.phase ~= "playing" then return end
    local lost = G.line_lost or ((why == "bail" or why == "off") and not cfg.count_bailed)
    if G.line_live and not lost and line_counts() then bank(G.line_peak) end
    C.reset_line()

    local p, r, t = G.current, G.round, C.now()
    G.scores[p] = G.scores[p] or {}
    local old = G.scores[p][r] or 0
    if G.attempt_best > old then
        G.scores[p][r] = G.attempt_best
        G.best_at[p] = t
    else
        G.scores[p][r] = old
    end
    G.new_best = old > 0 and G.attempt_best > old
    G.last_value = G.attempt_best
    G.last_player = p
    G.attempt_end = nil

    if why == "bail" or why == "off" then G.fx.bail = t; C.sfx("bail")
    elseif why == "time" then G.fx.time = t; C.sfx("time")
    elseif why == "landed" and G.last_value > 0 and not G.new_best then C.sfx("ready") end
    if G.new_best then G.fx.best = t; C.sfx("best") end

    local round_over = plan_next(G.slot, G.attempt, G.starter)
    -- Zurück zum Marker: nach dem Zeitende sofort, sonst mit dem A des Nächsten
    if why == "time" and not round_over then C.return_home() end
    if round_over then
        G.reason = why
        finish_round()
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

local COMBO_START_MS = 4000   -- ein trick_started, das so lange her ist, gehört nicht mehr zur Kombo

-- Eine Line beginnt: im Spot Battle prüfen, ob ihr erster Trick am Spot war
local function line_begins()
    if cfg.mode ~= "spot" then return end
    local start = nil
    if G.combo_start and C.now() - (G.combo_start_at or 0) <= COMBO_START_MS then start = G.combo_start end
    local dist = C.spot_distance(start)
    G.combo_ok = dist == nil or dist <= cfg.radius
    if G.combo_ok then G.fx.spot_on = C.now() end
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
        if not G.line_live then line_begins() end
        G.line_live = true
        if not G.line_lost and v > G.line_peak then G.line_peak = v end
    elseif G.line_live then
        -- Line ist zu Ende (Timer abgelaufen, Punkte gebucht)
        local counts, lost = line_counts(), G.line_lost
        if counts and (not lost or cfg.count_bailed) then bank(G.line_peak) end
        C.reset_line()
        if counts then
            end_attempt(lost and "broken" or "landed")
        else
            G.fx.miss = C.now()   -- Kombo abseits des Spots: zählt nicht, weiterfahren
        end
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
            if G.phase == "pick" then spot_set() else C.capture_home() end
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
reskate.on("trick_started", function(e)
    -- erster Trick einer neuen Kombo: wo sie beginnt (für das Spot Battle)
    if G.phase ~= "playing" or G.line_live or type(e) ~= "table" or not e.at then return end
    if G.combo_start and C.now() - (G.combo_start_at or 0) <= COMBO_START_MS then return end
    G.combo_start, G.combo_start_at = e.at, C.now()
end)

reskate.on("line_broken", function()
    if not cfg.enabled or G.phase ~= "playing" then return end
    -- Die Line ist weg: ihr Höchstwert zählt (standardmäßig) bis zum Bruch.
    if cfg.count_bailed and line_counts() then bank(G.line_peak) end
    G.line_lost = true
    G.line_peak = 0
end)

reskate.on("bail", function()
    if cfg.enabled and G.phase == "playing" then end_attempt("bail") end
end)

reskate.on("bail_end", function()
    if G.phase == "ready" and G.waiting_bail then G.bail_up_at = C.now() end
end)

-- Levelwechsel: Startpunkt und Spot gelten nicht mehr; die Runde wählt ihren Spot neu
local function level_changed()
    G.home, G.spot = nil, nil
    G.inject_at, G.await_return = nil, false
    if G.phase == "ready" or G.phase == "countdown" or G.phase == "playing" or G.phase == "pick" then
        C.reset_line()
        enter_pick(G.picker, "level")
    end
end
reskate.on("level_unloading", level_changed)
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
    local ph = G.phase
    if ph == "pick" and G.shuffle and not G.shuffle_sounded and t - G.phase_at >= C.SHUFFLE_MS then
        G.shuffle_sounded = true
        C.sfx("ready")
    elseif ph == "countdown" then
        local since = t - G.phase_at
        if since >= C.GO_DELAY_MS and (not G.await_return or since >= C.RETURN_WAIT_MS) then begin_attempt() end
    elseif ph == "playing" then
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
    elseif ph == "round_end" and t - G.phase_at >= C.ROUND_END_MS then
        G.round = G.round + 1
        enter_pick(G.round_winner or G.picker, "round")
    elseif ph == "over" and t - G.phase_at >= C.OVER_MS then
        C.set_phase("idle")
    end
end)

C.end_attempt = end_attempt
C.enter_ready = enter_ready
C.line_counts = line_counts
C.ready_ok = ready_ok
C.start_countdown = start_countdown
C.start_game = start_game
C.take_next = take_next
