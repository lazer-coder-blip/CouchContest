-- Couch Contest – HUD-Spalte unten links, rote Ränder, Hinweise.
local C = require("ctx")
local G = C.G
local T = C.T
local cfg = C.cfg

---------------------------------------------------------------------------------------------------
-- Overlay: Elemente
---------------------------------------------------------------------------------------------------
-- Restzeit als Text und Farbe/Größe (letzte 10 s rot, jede Sekunde ein Puls)
local function clock_face()
    local left = math.max(0, G.attempt_end - C.now())
    local s = math.ceil(left / 1000)
    local label = string.format("%d:%02d", math.floor(s / 60), s % 60)
    if s > 10 then return label, T.text, 1 end
    local frac = 1 - (s - left / 1000)      -- 0 direkt nach dem Sekundenwechsel
    return label, T.danger, 1 + 0.25 * (1 - C.out_cubic(frac * 2.5))
end

-- Couch Contest-Spalte unten links, über Trick-Namen und Meldungen des Spiels:
--   ROUND 2/5  TRY 2/3                0:42     (Orange wie "LINE:", Uhr weiß)
--   Ari                +1,250       12,300     (aktiv: Pinselstrich darunter)
--   Rob                              9,800     (gedämpft)
local function draw_stack(d, k, W, H)
    local x0, x1 = C.HUD_X * k, C.HUD_RIGHT * k
    local rows = cfg.players
    local foot = G.phase == "setup" and 1 or 0
    local top = (C.HUD_BOTTOM - (rows + foot) * C.ROW - 34) * k
    local up = G.phase == "ready" and G.next_player or G.current
    local r = G.phase == "ready" and G.next_round or G.round

    local head
    if G.phase == "setup" then head = "COUCH CONTEST"
    elseif G.phase == "over" then head = "FINAL"
    else head = C.round_short(r) end
    if C.running() and cfg.attempts > 1 then
        local a = G.phase == "ready" and G.next_attempt or G.attempt
        head = head .. string.format("   TRY %d/%d", a, cfg.attempts)
    end
    C.text(d, x0, top, head, 20, T.label, "left", T.display)
    if G.phase == "playing" and G.attempt_end then
        local label, colour, scale = clock_face()
        local size = C.sz(24 * scale)
        C.text(d, x1, top - (size - 24) * k * 0.5 - 2 * k, label, size, colour, "right", T.figure)
    elseif cfg.fps and C.fps_value then
        C.text(d, x1, top, string.format("%d FPS", math.floor(C.fps_value + 0.5)), 16,
            C.fps_value >= 55 and T.muted or T.danger, "right", T.display)
    end

    for p = 1, rows do
        local y = top + 34 * k + (p - 1) * C.ROW * k
        local active = C.running() and p == up
        if active then C.brush(d, k, x0 - 6 * k, x1 + 4 * k, y + 26 * k, 8 * k, 1, 0.9) end
        local colour = active and T.text or T.muted
        C.text(d, x0, y, C.name_of(p), 24, colour, "left", T.display)
        local total = C.fmt(C.total_of(p))
        C.text(d, x1, y, total, 24, colour, "right", T.figure)
        if active then
            local row = G.scores[p]
            local this_round = math.max(row and row[r] or 0,
                G.phase == "playing" and math.max(G.attempt_best, G.line_lost and 0 or G.line_peak) or 0)
            if this_round > 0 then
                local tw = C.text_width(d, total, 24, T.figure)
                C.text(d, x1 - tw - 12 * k, y + 4 * k, "+" .. C.fmt(this_round), 18, T.label, "right", T.display)
            end
        end
    end
    if foot > 0 then
        C.text(d, x0, top + 34 * k + rows * C.ROW * k + 2 * k, "Double-tap select for the menu", 15, T.muted, "left", T.body)
    end
end

-- Sturz / Zeit abgelaufen: rote Ränder, die schnell verblassen
local function draw_edge_flash(d, k, W, H)
    local b, tm = C.since("bail"), C.since("time")
    local t = nil
    if b and b < 650 then t = b end
    if tm and tm < 650 and (not t or tm < t) then t = tm end
    if not t then return end
    local a = 0.45 * (1 - C.out_cubic(t / 650))
    local c = C.alpha(T.danger, a)
    local e = 18 * k
    d:rect(C.P(0, 0), C.P(W, e), {colour = c, fill = true})
    d:rect(C.P(0, H - e), C.P(W, H), {colour = c, fill = true})
    d:rect(C.P(0, e), C.P(e, H - e), {colour = c, fill = true})
    d:rect(C.P(W - e, e), C.P(W, H - e), {colour = c, fill = true})
end

-- Kurzer Hinweis an der Stelle der Couch Contest-Spalte ("COUCH CONTEST OFF" / "... ON")
local function draw_note(d, k, W, H)
    local t = C.since("note")
    if not t or t > 1800 or not G.note then return end
    local a = 1 - math.clamp((t - 1300) / 500, 0, 1)
    local y = (C.HUD_BOTTOM - 30) * k
    C.text(d, C.HUD_X * k, y, string.upper(G.note), 20, C.alpha(cfg.enabled and T.label or T.muted, a), "left", T.display)
end

C.draw_edge_flash = draw_edge_flash
C.draw_note = draw_note
C.draw_stack = draw_stack
