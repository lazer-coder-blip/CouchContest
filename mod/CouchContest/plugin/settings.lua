-- Couch Contest – Einstellungen: Standardwerte, Laden/Speichern, Spielernamen.
local C = require("ctx")

local CFG_KEY = "couchcontest_config"
local OLD_CFG_KEY = "regale_config"   -- Vorgänger "Regale": Einstellungen einmal übernehmen

---------------------------------------------------------------------------------------------------
-- Einstellungen (gespeichert über reskate.storage)
---------------------------------------------------------------------------------------------------
local TIME_CHOICES = {0, 15, 20, 30, 45, 60, 90, 120, 180, 300}   -- Sekunden je Versuch, 0 = ohne Zeit
local RADIUS_CHOICES = {1.5, 2, 3, 4, 6}                           -- Spot-Toleranz in Metern
local MODES = {"line", "spot"}
local MODE_NAMES = {line = "Line Battle", spot = "Spot Battle"}

local cfg = {
    enabled = true,       -- Couch Contest an (aus = kein Overlay, keine Regeln, nur Select-Doppeltipp)
    mode = "line",        -- "line": eine Line je Versuch; "spot": eine Kombo, die am Spot beginnt
    players = 2,          -- Anzahl Spieler (1..8)
    rounds = 3,           -- Anzahl Runden, 0 = endlos
    attempts = 2,         -- Versuche je Spieler und Runde (1..9)
    time = 60,            -- Line Battle: Sekunden je Versuch, 0 = ohne Zeit
    spot_time = 20,       -- Spot Battle: Sekunden je Versuch, 0 = ohne Zeit
    spot_radius = 3,      -- Spot Battle: so nah muss die Kombo der vorgelegten Bahn kommen (Meter)
    names = {},           -- eigene Namen, sonst "Player N"
    multiplier = true,    -- Line-Wert = Punkte x Multiplikator (sonst nur die Punkte)
    count_bailed = true,  -- Line, in der man stürzt, zählt bis zum Sturz (nur per Konsole änderbar)
    sound = true,         -- Soundeffekte
    hidden = false,       -- Punktetafel ausgeblendet
    fps = false,          -- Bildrate anzeigen
}

local function load_cfg()
    local ok, saved = pcall(reskate.storage.get, CFG_KEY)
    if not ok or type(saved) ~= "table" then
        ok, saved = pcall(reskate.storage.get, OLD_CFG_KEY)
        if not ok or type(saved) ~= "table" then return end
    end
    if type(saved.players) == "number" then cfg.players = math.clamp(math.floor(saved.players), 1, 8) end
    if type(saved.rounds) == "number" then cfg.rounds = math.clamp(math.floor(saved.rounds), 0, 99) end
    if type(saved.attempts) == "number" then cfg.attempts = math.clamp(math.floor(saved.attempts), 1, 9) end
    if type(saved.time) == "number" then cfg.time = math.clamp(math.floor(saved.time), 0, 600) end
    if type(saved.spot_time) == "number" then cfg.spot_time = math.clamp(math.floor(saved.spot_time), 0, 600) end
    if type(saved.spot_radius) == "number" then cfg.spot_radius = math.clamp(saved.spot_radius, 1, 10) end
    if saved.mode == "line" or saved.mode == "spot" then cfg.mode = saved.mode end
    if type(saved.names) == "table" then
        cfg.names = {}
        for i, n in ipairs(saved.names) do
            if type(n) == "string" and i <= 8 then cfg.names[i] = string.sub(n, 1, 16) end
        end
    end
    for _, key in ipairs({"enabled", "multiplier", "sound", "hidden", "fps"}) do
        if type(saved[key]) == "boolean" then cfg[key] = saved[key] end
    end
end

local function save_cfg()
    pcall(reskate.storage.set, CFG_KEY, cfg)
end

-- Zeit je Versuch im eingestellten Modus (Sekunden, 0 = ohne)
local function attempt_time()
    return cfg.mode == "spot" and cfg.spot_time or cfg.time
end

local function name_of(p)
    local n = cfg.names[p]
    if n and n ~= "" then return n end
    return "Player " .. p
end

C.MODES = MODES
C.MODE_NAMES = MODE_NAMES
C.RADIUS_CHOICES = RADIUS_CHOICES
C.TIME_CHOICES = TIME_CHOICES
C.attempt_time = attempt_time
C.cfg = cfg
C.load_cfg = load_cfg
C.name_of = name_of
C.save_cfg = save_cfg
