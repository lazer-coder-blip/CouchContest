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

-- Couch-Contest-Spalte unten links, über Trick-Namen und Meldungen des Spiels:
--   LINE BATTLE                       0:42     (Orange wie "LINE:", rechts Uhr bzw. Runde)
--   Ari                +1,250       12,300     (aktiv: Pinselstrich darunter)
--   Rob                              9,800     (gedämpft)
-- Nur während eines Battles; vorher und nachher ist das HUD frei.
local function draw_stack(d, k, W, H)
    local x0, x1 = C.HUD_X * k, C.HUD_RIGHT * k
    local rows = cfg.players
    local top = (C.HUD_BOTTOM - rows * C.ROW - 34) * k
    local ph = G.phase
    local up
    if ph == "pick" then up = G.picker
    elseif ph == "round_end" then up = G.round_winner
    elseif ph == "ready" then up = G.next_player
    else up = G.current end
    local r = (ph == "ready") and G.next_round or G.round

    C.text(d, x0, top, string.upper(C.MODE_NAMES[cfg.mode]), 20, T.label, "left", T.display)
    if ph == "playing" and G.attempt_end then
        local label, colour, scale = clock_face()
        local size = C.sz(24 * scale)
        C.text(d, x1, top - (size - 24) * k * 0.5 - 2 * k, label, size, colour, "right", T.figure)
    elseif cfg.fps and C.fps_value then
        C.text(d, x1, top, string.format("%d FPS", math.floor(C.fps_value + 0.5)), 16,
            C.fps_value >= 55 and T.muted or T.danger, "right", T.display)
    else
        local label = cfg.rounds > 0 and string.format("%d/%d", r, cfg.rounds) or tostring(r)
        C.text(d, x1, top, label, 20, T.label, "right", T.display)
    end

    for p = 1, rows do
        local y = top + 34 * k + (p - 1) * C.ROW * k
        local active = p == up
        if active then C.brush(d, k, x0 - 6 * k, x1 + 4 * k, y + 26 * k, 8 * k, 1, 0.9) end
        local colour = active and T.text or T.muted
        C.text(d, x0, y, C.name_of(p), 24, colour, "left", T.display)
        local total = C.fmt(C.total_of(p))
        C.text(d, x1, y, total, 24, colour, "right", T.figure)
        if active and ph ~= "pick" then
            local row = G.scores[p]
            local live = (G.line_lost or not C.line_counts()) and 0 or G.line_peak
            local this_round = math.max(row and row[r] or 0,
                ph == "playing" and math.max(G.attempt_best, live) or 0)
            if this_round > 0 then
                local tw = C.text_width(d, total, 24, T.figure)
                C.text(d, x1 - tw - 12 * k, y + 4 * k, "+" .. C.fmt(this_round), 18, T.label, "right", T.display)
            end
        end
    end
end

-- Spot Battle: das Hindernis dezent markieren – eine feine, gestrichelte Linie direkt auf der
-- Oberfläche unter dem vorgelegten Trick (Raycast-Treffer), dazu kurze Querstriche an Anfang und Ende.
-- Gelb, sobald die laufende Kombo den Spot trifft. "SPOT" klein, nur vor dem Versuch.
local function draw_spot(d, k)
    if cfg.mode ~= "spot" then return end
    local pts = G.spot_ground or G.spot_path
    if not pts or #pts == 0 then return end
    local ph = G.phase
    if ph ~= "ready" and ph ~= "countdown" and ph ~= "playing" then return end
    local on = ph == "playing" and G.combo ~= nil and G.combo.near
    local style = {colour = on and C.alpha(T.signal, 0.9) or C.alpha(T.label, 0.55), thickness = 2}
    local lift = 0.04
    local function at(p) return vector.create(p.x, p.y + lift, p.z) end
    -- Striche: jedes zweite Segment
    for i = 2, #pts, 2 do d:world_line(at(pts[i - 1]), at(pts[i]), style) end
    -- Querstriche an den Enden (quer zur Richtung, 0,4 m)
    local function tick_at(p, q)
        local dx, dz = q.x - p.x, q.z - p.z
        local len = math.sqrt(dx * dx + dz * dz)
        if len < 0.01 then return end
        local nx, nz = -dz / len * 0.2, dx / len * 0.2
        d:world_line(vector.create(p.x + nx, p.y + lift, p.z + nz), vector.create(p.x - nx, p.y + lift, p.z - nz), style)
    end
    if #pts >= 2 then
        tick_at(pts[1], pts[2])
        tick_at(pts[#pts], pts[#pts - 1])
    end
    if ph ~= "playing" then
        local mid = pts[math.floor((#pts + 1) / 2)]
        d:world_text(vector.create(mid.x, mid.y + 0.6, mid.z), "SPOT", {font = T.display, size = 14,
            colour = C.alpha(T.label, 0.8), align = "centre", shadow = true})
    end
end

-- Spot Battle: Kombo, die den Spot nicht getroffen hat, zählt nicht – kurzer Hinweis über der Spalte
local function draw_miss(d, k, W, H)
    local t = C.since("miss")
    if not t or t > C.MISS_MS or G.phase ~= "playing" then return end
    local a = 1 - math.clamp((t - C.MISS_MS + 400) / 400, 0, 1)
    local top = (C.HUD_BOTTOM - cfg.players * C.ROW - 34 - 34) * k
    C.text(d, C.HUD_X * k, top, "MISSED THE SPOT", 20, C.alpha(T.danger, a), "left", T.display)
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
    local ms = G.note_ms or 1800
    if not t or t > ms or not G.note then return end
    local a = 1 - math.clamp((t - ms + 500) / 500, 0, 1)
    local y = (C.HUD_BOTTOM - 30) * k
    C.text(d, C.HUD_X * k, y, string.upper(G.note), 20, C.alpha(cfg.enabled and T.label or T.muted, a), "left", T.display)
end

C.draw_edge_flash = draw_edge_flash
C.draw_miss = draw_miss
C.draw_spot = draw_spot
C.draw_note = draw_note
C.draw_stack = draw_stack
