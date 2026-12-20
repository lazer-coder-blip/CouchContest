-- Couch Contest – Controller: Tastensperre, Tastendruck fürs Spiel, Select-Doppeltipp, Karte.
local C = require("ctx")
local G = C.G
local cfg = C.cfg

---------------------------------------------------------------------------------------------------
-- Controller: Select doppelt tippen = Couch Contest-Menü; einfach tippen (Karte) und halten (Replay-Editor)
-- gehen weiter ans Spiel. Auf der Karte vor einem Versuch startet A den Versuch.
---------------------------------------------------------------------------------------------------
-- Die Select-Taste wird dem Spiel weggenommen und vom Plugin ausgewertet. Ein einzelner Tipp wird
-- nach dem Doppeltipp-Fenster (0,3 s) ans Spiel gegeben, langes Halten sofort nach 0,25 s
-- durchgereicht. Solange das Menü oder die Karte zu sehen ist, sieht das Spiel keine Taste und
-- keinen Stick. Ist Couch Contest aus, schaltet der Doppeltipp es wieder an.
local BTN = {up = 0x1, down = 0x2, left = 0x4, right = 0x8, start = 0x10, back = 0x20,
    l3 = 0x40, r3 = 0x80, lb = 0x100, rb = 0x200, a = 0x1000, b = 0x2000, x = 0x4000, y = 0x8000}
local HIDE_ALL = 0xF32F            -- alles außer Start, L3, R3 (die nicht versteckt werden können)
local DOUBLE_MS = 300              -- Zeitfenster für den zweiten Tipp (Doppeltipp = Menü)
local HOLD_PASS_MS = 250           -- ab so langem Halten geht Select ans Spiel (Replay-Editor)
local TAP_MS = 120                 -- so lange wird ein einzelner Tipp ans Spiel gegeben (Karte)
local REPEAT_DELAY, REPEAT_MS = 350, 110

local M = {
    open = false,
    focus = 1,
    kb = nil,                      -- Bildschirmtastatur: {player, text, row, col}
    help = false,                  -- Seite "How to play"
    scroll = 0,                    -- erster sichtbarer Eintrag - 1
}
local pad = {bits = 0, prev = 0, sel = "idle", sel_at = 0,
    repeat_at = {}, hidden = -1, held = -1, paused = nil, swallow = 0, writing = false}

-- bitweises UND ohne bit32/Operatoren (läuft in Luau und im Test mit Lua 5.4)
local band = (bit32 and bit32.band) or function(a, b)
    local r, v = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + v end
        a, b, v = math.floor(a / 2), math.floor(b / 2), v * 2
    end
    return r
end

-- Nur aufrufen, wenn sich etwas ändert. Mit pause jeden Tick: ReSkate sperrt damit alle Eingaben
-- des Spiels für 0,5 s ab dem letzten Aufruf, die Sperre muss also laufend erneuert werden.
local function set_game_buttons(hidden, held, pause)
    pause = pause and true or false
    if pause then G.last_pause_at = C.now() end
    if pause or hidden ~= pad.hidden or held ~= pad.held or pause ~= pad.paused then
        local ok = pcall(reskate.input.game_buttons, hidden, held, pause)
        if ok then pad.hidden, pad.held, pad.paused = hidden, held, pause end
    end
end

-- Tasten für das Spiel drücken: reskate.input.write ersetzt den Controller (Recht input.write),
-- jeweils 100 ms lang, also jeden Tick erneuern; nil gibt den echten Controller zurück.
-- (Die "held"-Bits von game_buttons drücken nichts für das Spiel: sie halten Tasten nur fest.)
local BTN_NAMES = {up = 0x1, down = 0x2, left = 0x4, right = 0x8, start = 0x10, back = 0x20,
    left_stick = 0x40, right_stick = 0x80, lb = 0x100, rb = 0x200, a = 0x1000, b = 0x2000, x = 0x4000, y = 0x8000}
local function write_pad(mask)
    if mask == nil then
        if pad.writing then
            pad.writing = false
            pcall(reskate.input.write, nil)
        end
        return
    end
    local buttons = {}
    for name, bit in pairs(BTN_NAMES) do
        if band(mask, bit) ~= 0 then buttons[name] = true end
    end
    local ok, sent, why = pcall(reskate.input.write, {buttons = buttons})
    if not ok or sent == false then
        if not pad.write_warned then
            pad.write_warned = true
            reskate.log("Couch Contest: could not press buttons for the game: " .. tostring(ok and why or sent), "warn")
        end
    end
    pad.writing = true
end

local function pressed(name)
    local m = BTN[name]
    return band(pad.bits, m) ~= 0 and band(pad.prev, m) == 0
end

-- gedrückt oder gehalten mit Wiederholung (für das Steuerkreuz)
local function pressed_repeat(name)
    local m = BTN[name]
    local t = C.now()
    if band(pad.bits, m) == 0 then pad.repeat_at[name] = nil; return false end
    if band(pad.prev, m) == 0 then pad.repeat_at[name] = t + REPEAT_DELAY; return true end
    if pad.repeat_at[name] and t >= pad.repeat_at[name] then pad.repeat_at[name] = t + REPEAT_MS; return true end
    return false
end

-- Select-Auswertung (pad.sel):
--   "idle"     nichts gedrückt
--   "down"     gedrückt, noch unklar ob Tipp oder Halten
--   "passhold" lang gehalten: wird ans Spiel durchgereicht (Replay-Editor), bis losgelassen
--   "wait2"    einmal getippt: wartet kurz auf einen zweiten Tipp
--   "tap"      ein einzelner Tipp wird gerade ans Spiel gegeben (Karte)
--   "swallow"  Taste wird verschluckt, bis sie losgelassen ist (nach Doppeltipp / Menü zu)
local function pad_tick()
    local ok, bits = pcall(reskate.input.pad_bits)
    pad.prev = pad.bits
    pad.bits = (ok and type(bits) == "number") and bits or 0
    local t = C.now()
    local back = band(pad.bits, BTN.back) ~= 0
    local back_pressed = back and band(pad.prev, BTN.back) == 0

    if M.open then
        -- Menü offen: das Spiel bekommt nichts (Tasten versteckt, Sticks pausiert)
        if back_pressed then
            C.close_menu()
            pad.sel = "swallow"
        else
            C.menu_input()
        end
        if M.open then set_game_buttons(HIDE_ALL, 0, true); return end
    end

    local s = pad.sel
    if s == "idle" then
        if back_pressed then pad.sel, pad.sel_at = "down", t end
    elseif s == "down" then
        if not back then
            pad.sel, pad.sel_at = "wait2", t
        elseif t - pad.sel_at >= HOLD_PASS_MS then
            pad.sel = "passhold"
        end
    elseif s == "passhold" then
        if not back then pad.sel = "idle" end
    elseif s == "wait2" then
        if back_pressed then
            pad.sel = "swallow"
            if cfg.enabled then
                C.open_menu()
                set_game_buttons(HIDE_ALL, 0, true)
                return
            end
            C.set_enabled(true)
        elseif t - pad.sel_at >= DOUBLE_MS then
            pad.sel, pad.sel_at = "tap", t
        end
    elseif s == "tap" then
        if t - pad.sel_at >= TAP_MS then pad.sel = "idle" end
        if back_pressed then pad.sel, pad.sel_at = "down", t end
    elseif s == "swallow" then
        if not back then pad.sel = "idle" end
    end

    -- Rücksprung zum Marker: nach Ablauf der Eingabesperre D-pad oben kurz für das Spiel drücken,
    -- sonst nichts durchlassen
    if G.inject_at then
        if t < G.inject_at then
            set_game_buttons(HIDE_ALL, 0, false)
            return
        elseif t < G.inject_at + C.INJECT_MS then
            set_game_buttons(0, 0, false)
            write_pad(BTN.up)
            return
        end
        write_pad(nil)
        G.inject_at = nil
        pad.swallow = t + 150
    end

    -- Karte: das Spiel wartet, A startet den Versuch
    if cfg.enabled and G.phase == "ready" then
        if C.ready_ok() and pressed("a") then
            C.start_countdown()
            pad.swallow = t + C.GO_DELAY_MS + 150    -- das A selbst nicht ans Spiel geben
            if G.inject_at then return end
        else
            set_game_buttons(HIDE_ALL, 0, true)
            return
        end
    end

    -- Ergebnis: A schließt es (das Plugin verschwindet aus dem HUD)
    if G.phase == "over" and t - G.phase_at >= 1500 and pressed("a") then
        C.set_phase("idle")
        pad.swallow = t + 150
    end

    if t < pad.swallow then
        write_pad(nil)
        set_game_buttons(HIDE_ALL, 0, false)
    elseif pad.sel == "passhold" then
        -- Select wird noch gehalten: einfach nicht mehr verstecken
        write_pad(nil)
        set_game_buttons(0, 0, false)
    elseif pad.sel == "tap" then
        -- der Tipp ist schon vorbei: Select für das Spiel kurz drücken (Rest des Controllers wie echt)
        set_game_buttons(0, 0, false)
        local bits = pad.bits
        if band(bits, BTN.back) == 0 then bits = bits + BTN.back end
        write_pad(bits)
    else
        write_pad(nil)
        -- Während eines Versuchs ist D-pad oben gesperrt: halten würde den Marker (den Spot) versetzen,
        -- tippen den Versuch abbrechen. Den Rücksprung löst das Plugin selbst aus.
        local guard = cfg.enabled and (G.phase == "playing" or G.phase == "countdown")
        set_game_buttons(guard and (BTN.back + BTN.up) or BTN.back, 0, false)
    end
end

reskate.on("tick", pad_tick)

reskate.on("unload", function()
    pcall(reskate.input.write, nil)
    pcall(reskate.input.game_buttons, 0, 0, false)
end)

-- Tastatur: Strg+F5 öffnet/schließt das Menü (im Binds-Menü von ReSkate umlegbar)
pcall(reskate.input.bind, "Couch Contest: menu", "Ctrl+F5")
reskate.on("action", function(name)
    if name == "Couch Contest: menu" then
        if not cfg.enabled then C.set_enabled(true)
        elseif M.open then C.close_menu() else C.open_menu() end
    end
end)

C.M = M
C.pad = pad
C.pressed = pressed
C.pressed_repeat = pressed_repeat
