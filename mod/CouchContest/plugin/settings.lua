-- Couch Contest – Einstellungen: Standardwerte, Laden/Speichern, Spielernamen.
local C = require("ctx")

local CFG_KEY = "couchcontest_config"
local OLD_CFG_KEY = "regale_config"   -- Vorgänger "Regale": Einstellungen einmal übernehmen

---------------------------------------------------------------------------------------------------
-- Einstellungen (gespeichert über reskate.storage)
---------------------------------------------------------------------------------------------------
local TIME_MIN, TIME_MAX, TIME_STEP = 5, 300, 5   -- Zeit je Versuch: 5 s bis 5 min in 5-s-Schritten
local MAX_PLAYERS = 4
local MODES = {"line", "spot"}
local MODE_NAMES = {line = "Line Battle", spot = "Spot Battle"}

local cfg = {
    enabled = true,       -- Couch Contest an (aus = kein Overlay, keine Regeln, nur Select-Doppeltipp)
    mode = "line",        -- "line": eine Line je Versuch; "spot": eine Kombo, die am Spot beginnt
    players = 2,          -- Anzahl Spieler (1..MAX_PLAYERS)
    rounds = 3,           -- Anzahl Runden, 0 = endlos
    attempts = 2,         -- Versuche je Spieler und Runde (1..9)
    time = 60,            -- Line Battle: Sekunden je Versuch (TIME_MIN..TIME_MAX)
    spot_time = 20,       -- Spot Battle: Sekunden je Versuch
    names = {},           -- eigene Namen, sonst "Player N"
    multiplier = true,    -- Line-Wert = Punkte x Multiplikator (sonst nur die Punkte)
    count_bailed = true,  -- Line, in der man stürzt, zählt bis zum Sturz (nur per Konsole änderbar)
    sound = true,         -- Soundeffekte
    hidden = false,       -- Punktetafel ausgeblendet
    fps = false,          -- Bildrate anzeigen (nur per Konsole)
}

local function load_cfg()
    local ok, saved = pcall(reskate.storage.get, CFG_KEY)
    if not ok or type(saved) ~= "table" then
        ok, saved = pcall(reskate.storage.get, OLD_CFG_KEY)
        if not ok or type(saved) ~= "table" then return end
    end
    if type(saved.players) == "number" then cfg.players = math.clamp(math.floor(saved.players), 1, MAX_PLAYERS) end
    if type(saved.rounds) == "number" then cfg.rounds = math.clamp(math.floor(saved.rounds), 0, 99) end
    if type(saved.attempts) == "number" then cfg.attempts = math.clamp(math.floor(saved.attempts), 1, 9) end
    -- alte Werte (0 = ohne Zeit, krumme Sekunden) auf das 5-s-Raster
    local function secs(v, default)
        if type(v) ~= "number" or v < TIME_MIN then return default end
        return math.clamp(math.floor(v / TIME_STEP + 0.5) * TIME_STEP, TIME_MIN, TIME_MAX)
    end
    cfg.time = secs(saved.time, cfg.time)
    cfg.spot_time = secs(saved.spot_time, cfg.spot_time)
    if saved.mode == "line" or saved.mode == "spot" then cfg.mode = saved.mode end
    if type(saved.names) == "table" then
        cfg.names = {}
        for i, n in ipairs(saved.names) do
            if type(n) == "string" and i <= MAX_PLAYERS then cfg.names[i] = string.sub(n, 1, 16) end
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
C.MAX_PLAYERS = MAX_PLAYERS
C.TIME_MAX = TIME_MAX
C.TIME_MIN = TIME_MIN
C.TIME_STEP = TIME_STEP
C.attempt_time = attempt_time
C.cfg = cfg
C.load_cfg = load_cfg
C.name_of = name_of
C.save_cfg = save_cfg
