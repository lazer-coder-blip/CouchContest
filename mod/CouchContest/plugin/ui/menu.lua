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
    cfg.players = math.clamp(cfg.players + delta, 1, 8)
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

-- nächster Wert aus einer Liste (läuft im Kreis), ausgehend vom größten Eintrag <= current
local function step_choice(list, current, delta)
    local idx = 1
    for i, v in ipairs(list) do if v <= current then idx = i end end
    return list[(idx - 1 + delta) % #list + 1]
end

-- Zeit des eingestellten Modus
local function change_time(delta)
    local key = cfg.mode == "spot" and "spot_time" or "time"
    cfg[key] = step_choice(C.TIME_CHOICES, cfg[key], delta)
    C.save_cfg()
end

local function change_radius(delta)
    if C.running() then return end
    cfg.spot_radius = step_choice(C.RADIUS_CHOICES, cfg.spot_radius, delta)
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
    if s % 60 == 0 then return string.format("%d min", math.floor(s / 60)) end
    if s > 60 then return string.format("%d:%02d", math.floor(s / 60), s % 60) end
    return string.format("%d s", s)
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

local function menu_items()
    local items = {}
    if C.running() then
        if G.phase == "ready" or G.phase == "countdown" or G.phase == "playing" then
            table.insert(items, {id = "skip", label = "Skip turn"})
        end
        table.insert(items, {id = "stop", label = "End battle"})
    else
        table.insert(items, {id = "start", label = "Start battle"})
        table.insert(items, {id = "mode", label = "Mode", value = C.MODE_NAMES[cfg.mode]})
        table.insert(items, {id = "players", label = "Players", value = tostring(cfg.players)})
        table.insert(items, {id = "rounds", label = "Rounds", value = cfg.rounds > 0 and tostring(cfg.rounds) or "Endless"})
        table.insert(items, {id = "attempts", label = "Attempts", value = tostring(cfg.attempts)})
        if cfg.mode == "spot" then
            table.insert(items, {id = "radius", label = "Spot size", value = string.format("%g m", cfg.spot_radius)})
        end
    end
    table.insert(items, {id = "time", label = "Time", value = time_label(C.attempt_time())})
    for p = 1, cfg.players do
        local n = cfg.names[p]
        table.insert(items, {id = "name", player = p, label = "Player " .. p,
            value = (n and n ~= "") and n or "Rename", quiet = not (n and n ~= "")})
    end
    table.insert(items, {id = "multi", label = "Multiplier", value = cfg.multiplier and "On" or "Off"})
    table.insert(items, {id = "sound", label = "Sound", value = cfg.sound and "On" or "Off"})
    table.insert(items, {id = "hidden", label = "Scoreboard", value = cfg.hidden and "Off" or "On"})
    table.insert(items, {id = "fps", label = "Frame rate", value = cfg.fps and "On" or "Off"})
    if G.battle_done and not C.running() then table.insert(items, {id = "last", label = "Last battle"}) end
    table.insert(items, {id = "off", label = "Turn off Couch Contest"})
    return items
end

local function close_menu()
    M.open, M.kb = false, nil
    pad.swallow = C.now() + 250     -- Taste, die das Menü schloss, nicht ans Spiel durchlassen
end

local function open_menu()
    M.open, M.kb, M.focus = true, nil, 1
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
    elseif id == "radius" then change_radius(dir == 0 and 1 or dir)
    elseif id == "last" then if dir == 0 then show_last(); close_menu() end
    elseif id == "players" then change_players(dir)
    elseif id == "rounds" then change_rounds(dir)
    elseif id == "attempts" then change_attempts(dir == 0 and 1 or dir)
    elseif id == "time" then change_time(dir == 0 and 1 or dir)
    elseif id == "name" then
        if dir == 0 then
            -- leeres Feld; B bricht ab und lässt den alten Namen stehen
            M.kb = {player = item.player, text = "", row = 1, col = 1}
        end
    elseif id == "multi" then cfg.multiplier = not cfg.multiplier; C.save_cfg()
    elseif id == "sound" then cfg.sound = not cfg.sound; C.save_cfg(); C.sfx("ready")
    elseif id == "hidden" then toggle_hidden()
    elseif id == "fps" then cfg.fps = not cfg.fps; C.save_cfg()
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
    local items = menu_items()
    if M.focus > #items then M.focus = #items end
    if C.pressed_repeat("up") then M.focus = (M.focus - 2) % #items + 1 end
    if C.pressed_repeat("down") then M.focus = M.focus % #items + 1 end
    local item = items[M.focus]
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

local function draw_menu(d, k, W, H)
    if M.kb then draw_keyboard(d, k, W, H); return end
    local items = menu_items()
    local pad = T.pad * k * 1.4
    local row_h = 32 * k
    local w = 380 * k
    local h = 72 * k + #items * row_h + 48 * k
    local x0, y0 = W / 2 - w / 2, H / 2 - h / 2
    local x1 = x0 + w
    C.panel(d, k, x0, y0, x1, y0 + h)
    C.text(d, x0 + pad, y0 + 18 * k, "Couch Contest", 24, T.text, "left", T.display)
    C.hairline(d, k, x0 + pad, x1 - pad, y0 + 60 * k)
    for i, item in ipairs(items) do
        local y = y0 + 72 * k + (i - 1) * row_h
        local sel = i == M.focus
        if sel then C.marker(d, k, x0, y + 2 * k, row_h - 10 * k) end
        C.text(d, x0 + pad, y, item.label, 17, sel and T.text or T.muted, "left", T.figure)
        if item.value then
            local c = sel and T.signal or (item.quiet and T.muted or T.text)
            C.text(d, x1 - pad, y, item.value, 17, c, "right", T.figure)
        end
    end
    C.text(d, x0 + pad, y0 + h - 36 * k, "B to close", 13, T.muted, "left", T.body)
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
