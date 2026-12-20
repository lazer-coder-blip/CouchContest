-- Couch Contest – Design-Tokens und Zeichen-Helfer im Stil des skate.-HUDs.
local C = require("ctx")
local G = C.G
local cfg = C.cfg

---------------------------------------------------------------------------------------------------
-- Overlay: Design-Tokens
---------------------------------------------------------------------------------------------------
-- Das Overlay gehört zum HUD des Spiels unten links (Multiplikator-Kreis, Punkte, "LINE:" mit dem
-- gelb-orangen Pinselstrich): keine Kästen, weiße Montserrat ExtraBold mit Schatten (dieselbe Schrift,
-- die ReSkate passend zum skate.-HUD mitbringt), Orange für Beschriftungen wie "LINE:", der Pinselstrich
-- unter dem aktiven Spieler. Nur das Menü behält einen Kasten.
-- Maße in Pixeln bei 1080 Zeilen (k skaliert Positionen; Schriftgrößen skaliert ReSkate selbst).
-- Gemessen bei 2560x1440 und umgerechnet: Trick-Name links bei x 137 / y 853, Meldungen ("Returned
-- to Marker") bei y 766, Line-Strich x 170..368 / y 984..1002. Die Couch Contest-Spalte steht darüber.
local T = {
    surface = "#0c0c0ee0",   -- Menü-Fläche
    hair = "#ffffff24",      -- Haarlinien (Menü)
    text = "#ffffff",
    muted = "#ffffffa8",     -- Weiß, gedämpft (Mitspieler, Hinweise)
    label = "#f88010",       -- Orange der HUD-Beschriftung ("LINE:")
    signal = "#f8b800",      -- Gelb des Pinselstrichs: aktiv, Auswahl, Go, Sieg
    signal_deep = "#f8a008", -- untere Kante des Pinselstrichs
    on_signal = "#1a1206",
    danger = "#ff4d3d",      -- Sturz, Zeit abgelaufen
    display = "heading",     -- Montserrat ExtraBold
    body = "body",           -- Montserrat SemiBold
    figure = "heading",
    radius = 4,
    pad = 14,
}

local HUD_X = 137            -- linke Kante der HUD-Spalte (wie die Trick-Namen des Spiels)
local HUD_RIGHT = 368        -- rechte Kante (wie das Ende des Line-Strichs)
local HUD_BOTTOM = 728       -- Unterkante der Couch Contest-Spalte (über den Meldungen des Spiels)
local ROW = 34


local function P(x, y) return vector.create(x, y, 0) end

-- Farbe mit Deckkraft a (0..1), auch für Farben, die schon eine Deckkraft haben
local function alpha(c, a)
    local base = tonumber(string.sub(c, 8, 9), 16)
    a = math.clamp(a, 0, 1) * ((base or 255) / 255)
    return string.format("%s%02x", string.sub(c, 1, 7), math.floor(a * 255 + 0.5))
end

-- Easing (t von 0 bis 1)
local function out_cubic(t) t = math.clamp(t, 0, 1); local u = 1 - t; return 1 - u * u * u end
local function out_back(t)
    t = math.clamp(t, 0, 1)
    local c = 1.7
    local u = t - 1
    return 1 + (c + 1) * u * u * u + c * u * u
end

-- Schriftgröße auf gerade Werte runden: wenige Größen, wenige neue Glyphen im Atlas
local function sz(v) return math.max(4, math.floor(v / 2 + 0.5) * 2) end

local function text(d, x, y, s, size, colour, align, font)
    d:text(P(x, y), s, {font = font or T.figure, size = size, colour = colour or T.text,
        align = align or "left", shadow = true})
end

local function text_width(d, s, size, font)
    local ok, v = pcall(d.measure, d, s, {font = font or T.figure, size = size})
    if ok and v then return v.x end
    return #s * size * 0.6
end

local function panel(d, k, x0, y0, x1, y1, a)
    d:rect(P(x0, y0), P(x1, y1), {colour = a and alpha(T.surface, a) or T.surface, fill = true,
        rounding = T.radius * k})
end

local function hairline(d, k, x0, x1, y)
    d:rect(P(x0, y), P(x1, y + 1 * k), {colour = T.hair, fill = true})
end

local function marker(d, k, x, y, h)
    d:rect(P(x, y), P(x + 3 * k, y + h), {colour = T.signal, fill = true})
end

-- Pinselstrich wie unter "LINE:": nach rechts leicht ansteigend, rechts dicker, zwei Gelbtöne.
-- grow (0..1) zieht ihn von links auf.
local function brush(d, k, x0, x1, y, h, grow, a)
    grow = grow or 1
    if grow <= 0 then return end
    local xe = x0 + (x1 - x0) * grow
    local rise = (xe - x0) * 0.05
    a = a or 1
    d:poly({P(x0, y + h * 0.55), P(x0 + 3 * k, y + h * 0.25), P(xe, y - rise), P(xe + 2 * k, y - rise + h * 0.5),
        P(xe - 4 * k, y - rise + h), P(x0 + 6 * k, y + h)}, {colour = alpha(T.signal_deep, a), fill = true})
    d:poly({P(x0 + 2 * k, y + h * 0.4), P(xe, y - rise), P(xe - 2 * k, y - rise + h * 0.4), P(x0 + 4 * k, y + h * 0.6)},
        {colour = alpha(T.signal, a), fill = true})
end

local function round_label(r)
    if cfg.rounds > 0 then return string.format("Round %d of %d", r, cfg.rounds) end
    return string.format("Round %d", r)
end

-- kurze Form für die HUD-Beschriftung
local function round_short(r)
    if cfg.rounds > 0 then return string.format("ROUND %d/%d", r, cfg.rounds) end
    return string.format("ROUND %d", r)
end

local function since(key)
    local at = G.fx[key]
    if not at then return nil end
    return C.now() - at
end

C.HUD_BOTTOM = HUD_BOTTOM
C.HUD_RIGHT = HUD_RIGHT
C.HUD_X = HUD_X
C.P = P
C.ROW = ROW
C.T = T
C.alpha = alpha
C.brush = brush
C.hairline = hairline
C.marker = marker
C.out_back = out_back
C.out_cubic = out_cubic
C.panel = panel
C.round_label = round_label
C.round_short = round_short
C.since = since
C.sz = sz
C.text = text
C.text_width = text_width
