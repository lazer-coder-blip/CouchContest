-- Couch Contest – Startpunkt und Rücksprung zum Session-Marker.
local C = require("ctx")
local G = C.G
local cfg = C.cfg

---------------------------------------------------------------------------------------------------
-- Startpunkt: wo der Skater zu Beginn jedes Versuchs steht
---------------------------------------------------------------------------------------------------
-- Die API verrät die Marker-Position nicht. Darum merkt sich das Plugin die Position des Skaters,
-- wenn ein Marker gesetzt wird ("saved") und kurz nachdem man zu ihm zurückspringt ("returned");
-- vorher gilt die Stelle beim Spielstart. Beim Levelwechsel wird der Startpunkt verworfen.
local function skater_now()
    local ok, s = pcall(reskate.skater.get)
    if ok and type(s) == "table" and s.position then return s end
    return nil
end

local function capture_home()
    local s = skater_now()
    if s then G.home = {position = s.position, heading = s.heading} end
end

local function distance(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Zurück zum Start, aber nur wenn nötig (Abstand > 4 m):
--   "marker":   das Plugin tippt für das Spiel kurz D-pad oben, das Spiel springt selbst zum
--               Session-Marker. Das Spiel kennt dabei den Zustand am Marker (z. B. Drop-in an einer
--               Kante); ein Teleport baut den Skater neu auf und friert ihn dort ein.
--   "teleport": reskate.skater.teleport zur gemerkten Stelle (Ausweichlösung ohne Marker).
-- Gibt true zurück, wenn ein Rücksprung angestoßen wurde.
local function return_home()
    if cfg.reset == "off" then return false end
    local s = skater_now()
    local dist = (s and G.home) and distance(s.position, G.home.position) or nil
    if dist and dist < C.HOME_NEAR_M then return false end
    if cfg.reset == "marker" then
        -- erst tippen, wenn die Eingabesperre der Karte abgelaufen ist
        G.inject_at = math.max(C.now(), G.last_pause_at + C.PAUSE_MS)
        reskate.log("Couch Contest: returning to the session marker (D-pad up)")
        return true
    end
    if not s then return false end
    if not G.home or dist > C.HOME_FAR_M then capture_home(); return false end   -- anderer Level
    local ok, sent, why = pcall(reskate.skater.teleport, G.home.position, G.home.heading, {on_board = true})
    if not ok or not sent then
        reskate.log("Couch Contest: teleport failed: " .. tostring(ok and why or sent), "warn")
        return false
    end
    return true
end

C.capture_home = capture_home
C.return_home = return_home
