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
--   Spot Battle: Der Wählende setzt den Startpunkt und legt den Spot vor: sein nächster Trick an etwas
--                (Grind, Gap, Treppe, Ledge), den er steht, ist der Spot; kleine Ollies auf flachem
--                Boden sind Anfahrt (classify). Ihre Bahn wird aufgezeichnet; sie zählt
--                als sein erster Versuch. Stürzt er, legt er neu vor (ohne Wertung). Die anderen
--                müssen einen Trick stehen, dessen Bahn der vorgelegten nahekommt (SPOT_NEAR_M); Tricks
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
    G.picker, G.spot, G.spot_path, G.spot_tricks, G.setting = p, nil, nil, nil, false
    G.spot_ground = nil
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
    G.spot_path, G.spot_tricks, G.spot_ground = nil, nil, nil
    G.fx.spot = C.now()
    C.sfx("spot")
    if cfg.mode == "spot" then
        G.setting = true
        reskate.log("Couch Contest: start point set, " .. C.name_of(G.picker) .. " sets the spot")
        enter_ready("start_set")
    else
        G.setting = false
        reskate.log("Couch Contest: line start set")
        enter_ready("spot")
    end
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
    G.base_v = G.live_value or 0
    G.prev_v, G.landing, G.line_quiet_at = G.base_v, nil, nil
    G.rode, G.off_since = false, nil
    G.trail = {}
    local secs = C.attempt_time()
    if G.setting and secs > 0 then secs = math.max(secs, 45) end   -- Vorlegen: etwas mehr Zeit
    G.attempt_end = secs > 0 and (C.now() + secs * 1000) or nil
    G.last_tick_s = nil
    G.fx.go = C.now()
    C.sfx("go")
    reskate.log(string.format("Couch Contest: round %d, %s, attempt %d", G.round, C.name_of(G.current), G.attempt))
end

local function bank(v)
    if v > G.attempt_best then G.attempt_best = v end
end

-- Zählt die laufende Line? Im Spot Battle nur, wenn die Kombo den Spot getroffen hat (oder gerade
-- vorgelegt wird).
-- Im Spot Battle zählt nur ein gestandener Trick am Spot (check_landing), nie die Line an sich
local function line_counts()
    return cfg.mode ~= "spot"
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
    C.sfx("round")
    reskate.log(string.format("Couch Contest: round %d won by %s (%s)", r, C.name_of(G.round_winner), C.fmt(best)))
end

-- Den laufenden Versuch abschließen.
-- why: "set", "landed", "broken", "bail", "off", "marker", "time" oder "skip".
local function end_attempt(why)
    if G.phase ~= "playing" then return end
    if G.setting and why ~= "set" then
        -- Vorlegen misslungen: ohne Wertung noch einmal, derselbe Spieler
        C.reset_line()
        G.last_player, G.last_value, G.new_best, G.attempt_end = G.current, 0, false, nil
        if why == "skip" then enter_pick(G.picker, "repick"); return end
        local t = C.now()
        if why == "bail" or why == "off" then G.fx.bail = t; C.sfx("bail")
        elseif why == "time" then G.fx.time = t; C.sfx("time"); C.return_home() end
        G.next_player, G.next_slot, G.next_attempt, G.next_round = G.current, G.slot, G.attempt, G.round
        enter_ready("set_failed")
        return
    end
    G.setting = false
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
    elseif why == "set" then G.fx.best = t; C.sfx("spot")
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
-- Wert der Line, wie das HUD ihn zeigt. ReSkates "line" ist schon mit dem Multiplikator verrechnet
-- (trick_watch.h); ohne Multiplikator (Menü) wird er herausgerechnet.
-- Gibt außerdem zurück, ob gerade ein Trick läuft, und die Restzeit der Line (nil, wenn unbekannt).
local function hud_value()
    local ok, s = pcall(reskate.score.current)
    if not ok or type(s) ~= "table" then return 0, false, nil end
    G.score_ok = true
    local line = tonumber(s.line) or 0
    local mult = tonumber(s.multiplier) or 1
    if not cfg.multiplier and mult > 1 then line = line / mult end
    if type(s.trick) == "string" and s.trick ~= "" then G.hud_trick = s.trick end
    local timer = tonumber(s.timer)
    if timer and timer > 0 then G.timer_seen = true end
    return line, s.in_trick == true, G.timer_seen and timer or nil
end

---------------------------------------------------------------------------------------------------
-- Kombos und Spot (Spot Battle)
---------------------------------------------------------------------------------------------------
-- Die Bahn einer Kombo sind die Skater-Positionen vom ersten Trick bis kurz nach dem letzten
-- (alle 100 ms aufgezeichnet). Der Beginn kommt aus trick_started, sonst aus dem Anspringen des
-- Line-Zählers; das Ende aus trick_landed bzw. dem letzten Anstieg des Zählers.
local TRAIL_MS = 100
local TRAIL_MAX = 400          -- 40 s
local PATH_MAX = 40            -- so viele Punkte höchstens in der Spot-Bahn
local LAND_CONFIRM_MS = 700    -- so lange nach der Landung kein Sturz: gestanden
local SPOT_NEAR_M = 2.5        -- so nah muss ein Trick der vorgelegten Bahn kommen (automatisch, kein Menü)
-- Was ist ein Spot, was nur Anfahrt? Ein Trick zählt als Spot, wenn eins davon zutrifft:
local SPOT_DROP_M = 0.6        -- Höhenunterschied Absprung/Landung (Treppe, Gap, Ledge hoch)
local SPOT_OVER_M = 0.3        -- unter der Bahn lag etwas, das höher war als Absprung und Landung
local SPOT_AIR_MS = 1000       -- so lange in der Luft (großer Sprung, Rampe)
-- oder er enthielt einen Grind. Kleiner Ollie/Flip auf flachem Boden, kleine Treppe = Anfahrt.
local next_trail = 0

local function combo_open(t0)
    if not G.combo then G.combo = {t0 = t0 or C.now(), t1 = C.now(), tricks = {}, near = false} end
    return G.combo
end

-- Abstand eines Punkts zur Strecke a-b
local function seg_distance(p, a, b)
    local abx, aby, abz = b.x - a.x, b.y - a.y, b.z - a.z
    local len2 = abx * abx + aby * aby + abz * abz
    local s = 0
    if len2 > 0 then
        s = math.clamp(((p.x - a.x) * abx + (p.y - a.y) * aby + (p.z - a.z) * abz) / len2, 0, 1)
    end
    local dx, dy, dz = a.x + abx * s - p.x, a.y + aby * s - p.y, a.z + abz * s - p.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Kommt p der Spot-Bahn nahe genug?
local function near_spot(p)
    local path = G.spot_path
    if not path or not p then return false end
    if #path == 1 then return C.distance(p, path[1]) <= SPOT_NEAR_M end
    for i = 2, #path do
        if seg_distance(p, path[i - 1], path[i]) <= SPOT_NEAR_M then return true end
    end
    return false
end

-- Bahn der laufenden Kombo aus der Aufzeichnung (höchstens PATH_MAX Punkte)
local function window(t0, t1)
    local out = {}
    for _, s in ipairs(G.trail) do
        if s.t >= t0 and s.t <= t1 then table.insert(out, s) end
    end
    return out
end

local function combo_path(t0, t1)
    local c = G.combo
    if not c then return nil end
    local pts = {}
    for _, s in ipairs(window(t0 or c.t0 - 300, t1 or c.t1 + 150)) do table.insert(pts, s.pos) end
    if #pts == 0 then
        local s = C.skater_now()
        if s then pts[1] = s.position end
    end
    if #pts > PATH_MAX then
        local out, step = {}, (#pts - 1) / (PATH_MAX - 1)
        for i = 0, PATH_MAX - 1 do out[i + 1] = pts[math.floor(i * step + 0.5) + 1] end
        pts = out
    end
    return pts
end

-- Hindernis unter der Bahn: von jedem Punkt senkrecht nach unten tasten (world.raycast). Die
-- Treffer liegen auf der Oberfläche, über die der Trick ging (Rail, Ledge, Treppe, Boden).
local function ground_at(p)
    local ok, hit = pcall(reskate.world.raycast, vector.create(p.x, p.y + 0.3, p.z), vector.create(p.x, p.y - 4, p.z))
    if ok and type(hit) == "table" and hit.y then return hit end
    return nil
end

local function ground_under(path)
    local out = {}
    for _, p in ipairs(path) do
        local ok, hit = pcall(reskate.world.raycast, vector.create(p.x, p.y + 0.3, p.z),
            vector.create(p.x, p.y - 4, p.z))
        if ok and hit then table.insert(out, hit)
        else table.insert(out, vector.create(p.x, p.y - 0.9, p.z)) end   -- ohne Treffer: etwa Fußhöhe
    end
    return out
end

-- Vorgelegter Trick steht: seine Bahn ist der Spot, die Oberfläche darunter das Hindernis
local function define_spot(t0, t1)
    G.spot_path = combo_path(t0, t1)
    G.spot_ground = G.spot_path and ground_under(G.spot_path) or nil
    local names = {}
    for _, tr in ipairs(G.combo and G.combo.tricks or {}) do
        if tr.name and tr.name ~= "" then table.insert(names, tr.name) end
    end
    G.spot_tricks = #names > 0 and names or nil
    reskate.log(string.format("Couch Contest: spot set by %s (%d path points, %s)", C.name_of(G.current),
        G.spot_path and #G.spot_path or 0, table.concat(names, " + ")))
end

-- Alle 100 ms: Position aufzeichnen; trifft die laufende Kombo den Spot?
local function sample_trail(t)
    if t < next_trail then return end
    next_trail = t + TRAIL_MS
    local s = C.skater_now()
    if not s then return end
    local okst, st = pcall(reskate.skater.state)
    st = okst and type(st) == "string" and st or nil
    table.insert(G.trail, {t = t, pos = s.position, st = st})
    if #G.trail > TRAIL_MAX then table.remove(G.trail, 1) end
    local c = G.combo
    -- gelb nur in einem Trick (Luft/Grind) am Spot, nicht schon beim Anfahren
    if c and not c.near and cfg.mode == "spot" and not G.setting and st ~= "riding" and near_spot(s.position) then
        c.near = true
        G.fx.spot_on = t
    end
end

-- Landung melden (trick_landed oder Anstieg des Zählers nach einem Trick); bestätigt wird sie im
-- Tick, wenn LAND_CONFIRM_MS lang kein Sturz kam.
-- Ist der eben gelandete Trick (Absprung t0 bis Landung t1) ein Spot oder nur Anfahrt?
local function classify(t0, t1)
    local pts = window(t0 - 100, t1)
    if #pts == 0 then return false, "no path" end
    local air = 0
    for _, s in ipairs(pts) do
        if s.st == "grinding" then return true, "grind" end
        if s.st == "air" then air = air + TRAIL_MS end
    end
    if air >= SPOT_AIR_MS then return true, string.format("air %d ms", air) end
    local g0, g1 = ground_at(pts[1].pos), ground_at(pts[#pts].pos)
    if g0 and g1 and math.abs(g0.y - g1.y) >= SPOT_DROP_M then
        return true, string.format("drop %.1f m", g0.y - g1.y)
    end
    local base = math.max(g0 and g0.y or -1e9, g1 and g1.y or -1e9)
    if base > -1e8 then
        local step = math.max(1, math.floor(#pts / 10))
        for i = 2, #pts - 1, step do
            local g = ground_at(pts[i].pos)
            if g and g.y - base >= SPOT_OVER_M then return true, string.format("over %.1f m", g.y - base) end
        end
    end
    return false, string.format("flat, air %d ms", air)
end

local function note_landing(t, name)
    if G.phase ~= "playing" then return end
    if cfg.mode == "spot" then
        local t0 = G.trick_t0 or (t - 800)
        G.trick_t0 = nil
        local c = combo_open(t0)
        local spot, why = classify(t0, t)
        reskate.log(string.format("Couch Contest: trick landed, %s (%s)", spot and "spot" or "approach", why))
        if spot and not c.spot_t0 then c.spot_t0 = t0 end
    end
    -- Trickname: aus trick_landed, sonst die Überschrift des Score-HUDs
    name = (name and name ~= "") and name or G.hud_trick
    local c = G.combo
    if c and name and #c.tricks < 12 and (#c.tricks == 0 or c.tricks[#c.tricks].name ~= name) then
        table.insert(c.tricks, {name = name})
    end
    if G.landing then return end
    G.landing = {t = t}
end

local function line_ended(t, via)
    reskate.log(string.format("Couch Contest: line ended at %s (%s)", C.fmt(G.line_peak), via))
end

local function track_line()
    local v, in_trick, timer = hud_value()
    G.live_value = v
    if G.phase ~= "playing" then return end
    local t = C.now()
    if G.wait_zero then
        -- Rest einer Line von vorher abwarten: zählen, sobald der Zähler 0 zeigt oder sich ändert
        if v <= 0 or math.abs(v - (G.base_v or 0)) > 0.5 then
            G.wait_zero = false
            if v <= 0 then G.prev_v = 0; return end
        else
            return
        end
    end
    if in_trick and not G.was_in_trick and not G.trick_t0 then G.trick_t0 = t end
    G.was_in_trick = in_trick
    -- Zähler steigt, ohne dass ein Trick läuft: ein Trick ist gelandet
    if v > (G.prev_v or 0) + 0.5 and not in_trick then combo_open(t - 1000); note_landing(t) end
    G.prev_v = v
    -- Line-Ende auch über die Restzeit erkennen (falls der Zähler nicht auf 0 fällt)
    local timed_out = false
    if timer and G.line_live and not in_trick and timer <= 0 then
        G.line_quiet_at = G.line_quiet_at or t
        timed_out = t - G.line_quiet_at >= 300
    else
        G.line_quiet_at = nil
    end
    if v > 0 and not timed_out then
        local c = combo_open(t - 1000)
        if v > G.line_peak and not G.line_lost then c.t1 = math.max(c.t1, t) end
        G.line_live = true
        if not G.line_lost and v > G.line_peak then G.line_peak = v end
    elseif G.line_live then
        -- Line ist zu Ende (Timer abgelaufen, Punkte gebucht)
        line_ended(t, timed_out and "timer" or "zero")
        G.line_quiet_at = nil
        local lost = G.line_lost
        if cfg.mode == "spot" then
            -- Spot Battle: gewertet wird bei der Landung; eine noch unbestätigte Landung abwarten
            if G.landing and not lost then return end
            C.reset_line()
            return
        end
        local counts = line_counts()
        if counts and (not lost or cfg.count_bailed) then bank(G.line_peak) end
        C.reset_line()
        if counts then
            end_attempt(lost and "broken" or "landed")
        else
            G.fx.miss = t   -- Kombo abseits des Spots: zählt nicht, weiterfahren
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

-- Bestätigte Landung im Spot Battle: Vorlegen setzt den Spot, sonst zählt sie, wenn sie den Spot traf
local ON_FEET = {riding = true, grinding = true, planted = true, air = true}
local function check_landing(t)
    local l = G.landing
    if not l or t - l.t < LAND_CONFIRM_MS then return end
    G.landing = nil
    if cfg.mode ~= "spot" or G.line_lost then return end
    local ok, st = pcall(reskate.skater.state)
    if ok and type(st) == "string" and not ON_FEET[st] then return end   -- doch gestürzt / abgestiegen
    local c = combo_open(l.t)
    c.t1 = math.max(c.t1, l.t)
    if not c.spot_t0 then return end          -- nur Anfahrt (kleiner Ollie, flach): weiterfahren
    local t0, t1 = c.spot_t0 - 200, l.t + 150
    if G.setting then
        bank(G.line_peak)
        define_spot(t0, t1)
        C.reset_line()
        end_attempt("set")
        return
    end
    local hit = false
    for _, s in ipairs(window(t0, t1)) do
        if near_spot(s.pos) then hit = true; break end
    end
    if hit then
        reskate.log("Couch Contest: landed at the spot")
        bank(G.line_peak)
        C.reset_line()
        end_attempt("landed")
    else
        reskate.log("Couch Contest: landed away from the spot")
        c.spot_t0 = nil
        G.fx.miss = t
    end
end

---------------------------------------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------------------------------------
reskate.on("trick_started", function(e)
    -- erster Trick einer neuen Kombo: Beginn der Bahn
    if G.phase ~= "playing" then return end
    G.trick_t0 = G.trick_t0 or C.now()
    local c = combo_open(C.now())
    if type(e) == "table" and e.at and cfg.mode == "spot" and not G.setting and not c.near and near_spot(e.at) then
        c.near = true
        G.fx.spot_on = C.now()
    end
end)

reskate.on("trick_landed", function(e)
    if G.phase ~= "playing" or type(e) ~= "table" then return end
    local c = combo_open(C.now())
    c.t1 = C.now()
    note_landing(C.now(), type(e.name) == "string" and e.name or nil)
    if cfg.mode == "spot" and not G.setting and not c.near and (near_spot(e.started_at) or near_spot(e.landed_at)) then
        c.near = true
        G.fx.spot_on = C.now()
    end
end)

reskate.on("line_broken", function()
    if not cfg.enabled or G.phase ~= "playing" then return end
    G.landing, G.trick_t0 = nil, nil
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
    G.home, G.spot, G.spot_path, G.spot_ground = nil, nil, nil, nil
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
        sample_trail(t)
        check_landing(t)
        if G.phase == "playing" then track_board(t) end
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
