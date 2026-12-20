-- Couch Contest – Menü (Select doppelt), Bildschirmtastatur, Regel-Aktionen.
local C = require("ctx")
local G = C.G
local M = C.M
local pad = C.pad
local T = C.T
local cfg = C.cfg

---------------------------------------------------------------------------------------------------
-- Bedienung: Spielregeln-Aktionen
---------------------------------------------------------------------------------------------------
local function change_players(delta)
    if C.running() then return end
    cfg.players = math.clamp(cfg.players + delta, 1, C.MAX_PLAYERS)
    C.save_cfg()
end

local function change_rounds(delta)
    if C.running() then return end
    cfg.rounds = math.clamp(cfg.rounds + delta, 0, 99)
    C.save_cfg()
end

local function change_attempts(delta)
    if C.running() then return end
    cfg.attempts = math.clamp(cfg.attempts + delta, 1, 9)
    C.save_cfg()
end

-- Zeit des eingestellten Modus: 5 s bis 5 min in 5-s-Schritten (Taste halten wiederholt)
local function change_time(delta)
    local key = cfg.mode == "spot" and "spot_time" or "time"
    cfg[key] = math.clamp((cfg[key] or 60) + delta * C.TIME_STEP, C.TIME_MIN, C.TIME_MAX)
    C.save_cfg()
end

-- Spieler p entfernen (die Namen dahinter rücken auf)
local function remove_player(p)
    if C.running() or cfg.players <= 1 then return end
    for i = p, C.MAX_PLAYERS - 1 do cfg.names[i] = cfg.names[i + 1] end
    cfg.names[C.MAX_PLAYERS] = nil
    cfg.players = cfg.players - 1
    C.save_cfg()
end

local function change_mode(delta)
    if C.running() then return end
    local idx = 1
    for i, m in ipairs(C.MODES) do if m == cfg.mode then idx = i end end
    cfg.mode = C.MODES[(idx - 1 + delta) % #C.MODES + 1]
    C.save_cfg()
end

local function time_label(s)
    if s <= 0 then return "Off" end
    if s < 60 then return string.format("%d s", s) end
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- Den laufenden bzw. wartenden Versuch überspringen: der Nächste ist dran.
local function skip()
    if G.phase == "playing" then
        C.end_attempt("skip")
    elseif G.phase == "ready" or G.phase == "countdown" then
        if G.phase == "ready" then C.take_next() end
        G.phase = "playing"
        G.attempt_best = 0
        C.reset_line()
        C.end_attempt("skip")
    end
end

-- Battle abbrechen: alles verschwindet aus dem HUD
local function stop_game()
    C.set_phase("idle")
    G.attempt_end, G.spot, G.inject_at, G.await_return = nil, nil, nil, false
    C.reset_line()
    reskate.log("Couch Contest: battle ended")
end

-- Ergebnis des letzten Battles noch einmal zeigen
local function show_last()
    if not G.battle_done then return end
    C.set_phase("over")
    G.fx.win = C.now() - 7000   -- ohne Konfetti und Fanfare
end

local function toggle_hidden()
    cfg.hidden = not cfg.hidden
    C.save_cfg()
end

-- Bildschirmtastatur
local KB_ROWS = {
    {"A", "B", "C", "D", "E", "F", "G", "H", "I", "J"},
    {"K", "L", "M", "N", "O", "P", "Q", "R", "S", "T"},
    {"U", "V", "W", "X", "Y", "Z", "Ä", "Ö", "Ü", "-"},
    {"1", "2", "3", "4", "5", "6", "7", "8", "9", "0"},
    {"Space", "Delete", "Done"},
}
local LOWER = {["Ä"] = "ä", ["Ö"] = "ö", ["Ü"] = "ü"}
local function lower(ch) return LOWER[ch] or string.lower(ch) end

local function utf8_drop_last(s)
    -- letztes UTF-8-Zeichen entfernen
    local i = #s
    while i > 0 do
        local c = string.byte(s, i)
        if c < 0x80 or c >= 0xC0 then break end
        i = i - 1
    end
    return string.sub(s, 1, i - 1)
end

-- Einträge in Gruppen; {header = ...} ist eine Überschrift und nicht wählbar.
local function menu_items()
    local items = {}
    local function add(it) table.insert(items, it) end
    local function onoff(v) return v and "On" or "Off" end
    if C.running() then
        if G.phase == "ready" or G.phase == "countdown" or G.phase == "playing" then
            add({id = "skip", label = "Skip turn"})
        end
        add({id = "stop", label = "End battle"})
        add({header = "Options"})
        add({id = "time", label = "Time", value = time_label(C.attempt_time())})
        add({id = "sound", label = "Sound", value = onoff(cfg.sound)})
        add({id = "hidden", label = "Scoreboard", value = onoff(not cfg.hidden)})
    else
        add({id = "start", label = "Start battle", big = true})
        add({header = "Battle"})
        add({id = "mode", label = "Mode", value = C.MODE_NAMES[cfg.mode]})
        add({id = "rounds", label = "Rounds", value = cfg.rounds > 0 and tostring(cfg.rounds) or "Endless"})
        add({id = "attempts", label = "Attempts", value = tostring(cfg.attempts)})
        add({id = "time", label = "Time", value = time_label(C.attempt_time())})
        add({header = "Players"})
        for p = 1, cfg.players do
            add({id = "player", player = p, label = C.name_of(p), value = "P" .. p, quiet = true})
        end
        if cfg.players < C.MAX_PLAYERS then add({id = "add", label = "+ Add player"}) end
        add({header = "Options"})
        add({id = "multi", label = "Multiplier", value = onoff(cfg.multiplier)})
        add({id = "sound", label = "Sound", value = onoff(cfg.sound)})
        add({id = "hidden", label = "Scoreboard", value = onoff(not cfg.hidden)})
    end
    add({header = ""})
    if G.battle_done and not C.running() then add({id = "last", label = "Last battle"}) end
    add({id = "help", label = "How to play"})
    add({id = "off", label = "Turn off"})
    return items
end

local function close_menu()
    M.open, M.kb, M.help = false, nil, false
    pad.swallow = C.now() + 250     -- Taste, die das Menü schloss, nicht ans Spiel durchlassen
end

local function open_menu()
    M.open, M.kb, M.focus, M.help, M.scroll = true, nil, 1, false, 0
end

-- Couch Contest ganz an/aus. Aus: kein Overlay, keine Regeln, das Spiel bekommt alle Tasten (bis auf den
-- Select-Doppeltipp, der Couch Contest wieder anschaltet). Ein laufender Versuch wird nicht gewertet und
-- beginnt nach dem Anschalten neu.
local function set_enabled(on)
    cfg.enabled = on
    C.save_cfg()
    G.note, G.note_ms, G.fx.note = on and "Couch Contest on" or "Couch Contest off", nil, C.now()
    if not on then
        if G.phase == "playing" or G.phase == "countdown" then
            G.next_player, G.next_round, G.next_attempt = G.current, G.round, G.attempt
            G.next_slot, G.next_starter, G.shuffle = G.slot, G.starter, false
            C.reset_line()
            C.enter_ready("resume")
        end
        M.open, M.kb = false, nil
    end
    reskate.log("Couch Contest: " .. (on and "on" or "off"))
end

local function menu_activate(item, dir)
    local id = item.id
    if id == "start" then if dir == 0 then C.start_game(); close_menu() end
    elseif id == "skip" then skip(); close_menu()
    elseif id == "stop" then stop_game(); M.focus = 1
    elseif id == "mode" then change_mode(dir == 0 and 1 or dir)
    elseif id == "last" then if dir == 0 then show_last(); close_menu() end
    elseif id == "help" then if dir == 0 then M.help = true end
    elseif id == "add" then
        if dir == 0 and not C.running() and cfg.players < C.MAX_PLAYERS then
            change_players(1)
            M.kb = {player = cfg.players, text = "", row = 1, col = 1}
        end
    elseif id == "rounds" then change_rounds(dir)
    elseif id == "attempts" then change_attempts(dir == 0 and 1 or dir)
    elseif id == "time" then change_time(dir == 0 and 1 or dir)
    elseif id == "player" then
        if dir == 0 then
            -- leeres Feld; B bricht ab und lässt den alten Namen stehen
            M.kb = {player = item.player, text = "", row = 1, col = 1}
        end
    elseif id == "multi" then cfg.multiplier = not cfg.multiplier; C.save_cfg()
    elseif id == "sound" then cfg.sound = not cfg.sound; C.save_cfg(); C.sfx("ready")
    elseif id == "hidden" then toggle_hidden()
    elseif id == "off" then if dir == 0 then set_enabled(false); pad.swallow = C.now() + 250 end end
end

local function keyboard_input()
    local kb = M.kb
    local row = KB_ROWS[kb.row]
    if C.pressed_repeat("up") then kb.row = (kb.row - 2) % #KB_ROWS + 1 end
    if C.pressed_repeat("down") then kb.row = kb.row % #KB_ROWS + 1 end
    row = KB_ROWS[kb.row]
    if kb.col > #row then kb.col = #row end
    if C.pressed_repeat("left") then kb.col = (kb.col - 2) % #row + 1 end
    if C.pressed_repeat("right") then kb.col = kb.col % #row + 1 end
    local function finish()
        local s = (kb.text:gsub("^%s+", ""):gsub("%s+$", ""))
        cfg.names[kb.player] = s
        C.save_cfg()
        M.kb = nil
    end
    if C.pressed("a") then
        local key = row[kb.col]
        if key == "Space" then
            if #kb.text < 16 then kb.text = kb.text .. " " end
        elseif key == "Delete" then
            kb.text = utf8_drop_last(kb.text)
        elseif key == "Done" then
            finish(); return
        elseif #kb.text < 16 then
            -- erster Buchstabe (und nach Leerzeichen) groß, sonst klein
            local first = kb.text == "" or string.sub(kb.text, -1) == " "
            kb.text = kb.text .. (first and key or lower(key))
        end
    end
    if C.pressed("x") then kb.text = utf8_drop_last(kb.text) end
    if C.pressed("y") then if #kb.text < 16 then kb.text = kb.text .. " " end end
    if C.pressed("b") then M.kb = nil end           -- abbrechen, Name bleibt wie er war
    if C.pressed("start") then finish() end
end

local function menu_input()
    if M.kb then keyboard_input(); return end
    if M.help then
        if C.pressed("a") or C.pressed("b") then M.help = false end
        return
    end
    local items = menu_items()
    M.focus = math.clamp(M.focus, 1, #items)
    -- Überschriften überspringen
    local function move(dir)
        for _ = 1, #items do
            M.focus = (M.focus - 1 + dir) % #items + 1
            if not items[M.focus].header then return end
        end
    end
    if items[M.focus].header then move(1) end
    if C.pressed_repeat("up") then move(-1) end
    if C.pressed_repeat("down") then move(1) end
    local item = items[M.focus]
    if M.open and C.pressed("x") and item.id == "player" then
        remove_player(item.player)
        items = menu_items()
        if M.focus > #items or items[M.focus].header then move(-1) end
        return
    end
    if C.pressed_repeat("left") then menu_activate(item, -1) end
    if C.pressed_repeat("right") then menu_activate(item, 1) end
    if M.open and C.pressed("a") then menu_activate(item, 0) end
    if M.open and C.pressed("b") then close_menu() end
end

---------------------------------------------------------------------------------------------------
-- Menü zeichnen
---------------------------------------------------------------------------------------------------
local function draw_keyboard(d, k, W, H)
    local kb = M.kb
    local pad = T.pad * k * 1.4
    local w, h = 560 * k, 370 * k
    local x0, y0 = W / 2 - w / 2, H * 0.22
    local x1 = x0 + w
    C.panel(d, k, x0, y0, x1, y0 + h)
    C.text(d, x0 + pad, y0 + 18 * k, "Player " .. kb.player, 15, T.muted, "left", T.body)
    C.text(d, x0 + pad, y0 + 40 * k, kb.text .. "_", 30, T.text, "left", T.display)
    C.hairline(d, k, x0 + pad, x1 - pad, y0 + 88 * k)
    local ky = y0 + 104 * k
    for r, row in ipairs(KB_ROWS) do
        local cellw = (w - 2 * pad) / #row
        for c, key in ipairs(row) do
            local x = x0 + pad + (c - 1) * cellw
            local y = ky + (r - 1) * 40 * k
            local sel = r == kb.row and c == kb.col
            if sel then
                d:rect(C.P(x + 2 * k, y), C.P(x + cellw - 2 * k, y + 34 * k),
                    {colour = T.signal, fill = true, rounding = T.radius * k})
            end
            C.text(d, x + cellw / 2, y + 6 * k, key, #key > 1 and 15 or 19,
                sel and T.on_signal or T.text, "centre", T.figure)
        end
    end
    C.text(d, x0 + pad, y0 + h - 36 * k, "X delete      Start done      B cancel", 13, T.muted, "left", T.body)
end

-- Menü im Stil des Pause-Menüs von skate.: links ein dunkler Verlauf statt eines Kastens, großer
-- Titel, Einträge in Großbuchstaben; die Auswahl weiß mit dem gelben Pinselstrich darunter, ihr Wert
-- gelb mit Pfeilen. Viele Einträge (8 Namen) scrollen mit der Auswahl.
local MENU_X = 120             -- linke Kante (Pixel bei 1080 Zeilen)
local VALUE_X = 430            -- Spalte der Werte

local function menu_backdrop(d, k, W, H)
    local w = 760 * k
    d:gradient(C.P(0, 0), C.P(w, H), {"#000000e0", "#00000000", "#00000000", "#000000e0"})
end

local function menu_title(d, k, H, title, sub)
    local x = MENU_X * k
    local y = H * 0.12
    C.text(d, x, y, title, 40, T.text, "left", T.display)
    if sub then C.text(d, x + 2 * k, y + 54 * k, sub, 18, T.label, "left", T.display) end
end

local function draw_help(d, k, W, H)
    menu_backdrop(d, k, W, H)
    menu_title(d, k, H, "HOW TO PLAY", "ONE CONTROLLER, TAKE TURNS")
    local x, y = MENU_X * k, H * 0.12 + 110 * k
    local blocks = {
        {"LINE BATTLE", {
            "The picker sets the start with the session marker (hold D-pad up).",
            "Each attempt is one line from there: it ends when the game books it.",
            "Best attempt is your round score. The round winner picks the next start.",
        }},
        {"SPOT BATTLE", {
            "The picker sets a start point, then lands a trick on something: that is the spot.",
            "A grind, a gap, stairs, a ledge. Small ollies on flat ground are just the approach.",
            "Everyone else has to land a trick on the same spot. You have to land it.",
        }},
        {"EVERY ATTEMPT", {
            "Press A on the card: the game jumps back to the marker, then GO.",
            "Points count with the multiplier, a bailed line counts up to the bail.",
            "Most points after the last round wins.",
        }},
    }
    for _, b in ipairs(blocks) do
        C.text(d, x, y, b[1], 20, T.label, "left", T.display)
        y = y + 32 * k
        for _, line in ipairs(b[2]) do
            C.text(d, x, y, line, 17, C.alpha(T.text, 0.85), "left", T.body)
            y = y + 26 * k
        end
        y = y + 18 * k
    end
    C.text(d, x, H - 90 * k, "B back", 15, T.muted, "left", T.body)
end

-- Fußzeile passend zum gewählten Eintrag
local function menu_hint(item)
    if item.id == "player" then
        return cfg.players > 1 and not C.running() and "A rename      X remove      B close" or "A rename      B close"
    end
    if item.value then return "Left/Right change      B close" end
    return "A select      B close"
end

local ROW = 36
local HEAD = 46                -- Überschrift samt Abstand davor

local function draw_menu(d, k, W, H)
    if M.kb then draw_keyboard(d, k, W, H); return end
    if M.help then draw_help(d, k, W, H); return end
    local items = menu_items()
    menu_backdrop(d, k, W, H)
    local sub
    if C.running() then
        sub = string.upper(C.MODE_NAMES[cfg.mode]) .. (cfg.rounds > 0
            and string.format("   ROUND %d/%d", G.round, cfg.rounds) or string.format("   ROUND %d", G.round))
    else
        sub = "LOCAL BATTLES"
    end
    menu_title(d, k, H, "COUCH CONTEST", sub)
    local x, vx = MENU_X * k, VALUE_X * k
    local top = H * 0.12 + 112 * k
    local bottom = H - 130 * k
    -- Lage aller Einträge (in Pixeln bei k = 1), dann so verschieben, dass die Auswahl sichtbar ist
    local ys, y = {}, 0
    for i, it in ipairs(items) do
        if it.header then
            y = y + (i > 1 and 14 or 0)
            ys[i] = y
            y = y + (it.header ~= "" and HEAD - 14 or 0)
        else
            ys[i] = y
            y = y + (it.big and ROW + 8 or ROW)
        end
    end
    local view = (bottom - top) / k
    local fy = ys[M.focus] or 0
    local shift = math.clamp(fy + ROW * 2 - view, 0, math.max(0, y - view))
    for i, it in ipairs(items) do
        local iy = ys[i] - shift
        if iy >= -4 and iy + ROW <= view + 4 then
            local py = top + iy * k
            if it.header then
                if it.header ~= "" then
                    C.text(d, x, py + 6 * k, string.upper(it.header), 17, T.label, "left", T.display)
                end
            else
                local sel = i == M.focus
                local size = it.big and 30 or 23
                local label = string.upper(it.label)
                if sel then
                    local w = C.text_width(d, label, size, T.display)
                    C.brush(d, k, x - 6 * k, x + w + 8 * k, py + (size + 4) * k, 7 * k, 1, 0.95)
                end
                C.text(d, x, py, label, size, sel and T.text or C.alpha(T.text, 0.6), "left", T.display)
                if it.value then
                    local c
                    if sel and not it.quiet then c = T.signal
                    elseif it.quiet then c = C.alpha(T.text, 0.35)
                    else c = C.alpha(T.text, 0.75) end
                    local value = (sel and not it.quiet) and ("<  " .. it.value .. "  >") or it.value
                    C.text(d, vx, py, string.upper(value), size, c, "left", T.display)
                end
            end
        end
    end
    if shift > 0 then C.text(d, x, top - 26 * k, "...", 18, T.muted, "left", T.display) end
    if shift + view < y then C.text(d, x, bottom + 4 * k, "...", 18, T.muted, "left", T.display) end
    C.text(d, x, H - 90 * k, menu_hint(items[M.focus] or {}), 15, T.muted, "left", T.body)
end

C.change_attempts = change_attempts
C.change_players = change_players
C.change_rounds = change_rounds
C.close_menu = close_menu
C.draw_menu = draw_menu
C.menu_input = menu_input
C.open_menu = open_menu
C.set_enabled = set_enabled
C.skip = skip
C.stop_game = stop_game
C.time_label = time_label
C.toggle_hidden = toggle_hidden
