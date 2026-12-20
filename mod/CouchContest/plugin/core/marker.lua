-- Couch Contest – Spot, Startpunkt und Rücksprung zum Session-Marker.
local C = require("ctx")
local G = C.G

---------------------------------------------------------------------------------------------------
-- Startpunkt: wo der Skater zu Beginn jedes Versuchs steht
---------------------------------------------------------------------------------------------------
-- Die API verrät die Marker-Position nicht. Darum merkt sich das Plugin die Position des Skaters,
-- wenn ein Marker gesetzt wird ("saved") und kurz nachdem man zu ihm zurückspringt ("returned").
-- Der Spot einer Runde ist die Stelle, an der der wählende Spieler den Marker gesetzt hat.
-- Beim Levelwechsel werden Startpunkt und Spot verworfen.
local function skater_now()
    local ok, s = pcall(reskate.skater.get)
    if ok and type(s) == "table" and s.position then return s end
    return nil
end

local function capture_home()
    local s = skater_now()
    if s then G.home = {position = s.position, heading = s.heading} end
    return s
end

local function distance(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Abstand des Skaters (oder einer Position) zum Spot; nil, wenn es keinen gibt
local function spot_distance(pos)
    if not G.spot then return nil end
    if not pos then
        local s = skater_now()
        if not s then return nil end
        pos = s.position
    end
    return distance(pos, G.spot)
end

-- Zurück zum Start, aber nur wenn nötig (Abstand > 4 m): das Plugin tippt für das Spiel kurz
-- D-pad oben, das Spiel springt selbst zum Session-Marker. Das Spiel kennt dabei den Zustand am
-- Marker (z. B. Drop-in an einer Kante); ein Teleport würde den Skater neu aufbauen und dort
-- einfrieren, darum gibt es keinen.
-- Gibt true zurück, wenn ein Rücksprung angestoßen wurde.
local function return_home()
    local s = skater_now()
    local home = G.spot or (G.home and G.home.position)
    if s and home and distance(s.position, home) < C.HOME_NEAR_M then return false end
    -- erst tippen, wenn die Eingabesperre der Karte abgelaufen ist
    G.inject_at = math.max(C.now(), G.last_pause_at + C.PAUSE_MS)
    reskate.log("Couch Contest: returning to the session marker (D-pad up)")
    return true
end

C.capture_home = capture_home
C.distance = distance
C.return_home = return_home
C.skater_now = skater_now
C.spot_distance = spot_distance
