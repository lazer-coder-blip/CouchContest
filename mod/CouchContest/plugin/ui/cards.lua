-- Couch Contest – Karte vor dem Versuch, GO, Ergebnis mit Konfetti.
local C = require("ctx")
local G = C.G
local T = C.T
local cfg = C.cfg

-- Karte vor jedem Versuch, in der Mitte und ohne Kasten: was passiert ist, groß wer dran ist mit
-- Pinselstrich, dann "Press A".
local function draw_card(d, k, W, H)
    local t = C.now() - G.phase_at
    local enter = C.out_cubic(t / 260)
    local cx = W / 2
    local shake = 0
    local b = C.since("bail")
    if (G.reason == "bail" or G.reason == "off") and b and b < 420 then
        shake = math.sin(b * 0.09) * 10 * k * (1 - b / 420)
    end
    local mid = cx + shake
    local y0 = H * 0.27 + (1 - enter) * 24 * k

    local who, pts = C.name_of(G.last_player), C.fmt(G.last_value)
    local scored = G.last_value > 0
    local what, colour
    if G.reason == "start" or G.reason == "resume" then what, colour = C.round_label(G.next_round), T.text
    elseif G.reason == "bail" then what, colour = who .. (scored and (" bailed with " .. pts) or " bailed"), T.danger
    elseif G.reason == "off" then what, colour = who .. (scored and (" stepped off with " .. pts) or " stepped off"), T.danger
    elseif G.reason == "time" then what, colour = scored and (who .. " ran out of time with " .. pts) or (who .. " ran out of time"), T.danger
    elseif G.reason == "marker" then what, colour = scored and (who .. " scored " .. pts) or (who .. " reset"), T.text
    else what, colour = who .. " skipped", T.text end
    C.text(d, mid, y0, what, 20, C.alpha(colour, enter), "centre", T.display)

    -- neuer Bestwert in der Runde: Beschriftung, die aufspringt
    local bt = C.since("best")
    if G.new_best and bt then
        local pop = C.out_back(bt / 340)
        C.text(d, mid, y0 - 30 * k - (pop - 1) * 6 * k, "NEW BEST", C.sz(18 * pop), T.label, "centre", T.display)
    end

    -- Name: bei neuer Runde laufen die Namen durch, bis der Startspieler stehen bleibt
    local settle = G.shuffle and C.SHUFFLE_MS or 60
    local name_y = y0 + 32 * k
    local name, ncol, nsize = C.name_of(G.next_player), T.text, 54
    if G.shuffle and t < C.SHUFFLE_MS then
        local step = math.floor(t / (60 + t * 0.12))
        name, ncol, nsize = C.name_of((G.next_player + step) % cfg.players + 1), C.alpha(T.muted, enter), 48
    else
        local pop = C.out_back((t - settle) / 380)
        nsize = C.sz(54 * (0.8 + 0.2 * pop))
        ncol = C.alpha(T.text, math.clamp((t - settle) / 180, 0, 1))
        local w = C.text_width(d, name, 54, T.display)
        C.brush(d, k, mid - w / 2 - 10 * k, mid + w / 2 + 10 * k, name_y + 58 * k, 10 * k,
            C.out_cubic((t - settle - 120) / 300), 0.95)
    end
    C.text(d, mid, name_y + (54 - nsize) * k * 0.5, name, nsize, ncol, "centre", T.display)

    local sub
    if G.shuffle and t >= C.SHUFFLE_MS then sub = "STARTS THIS ROUND"
    elseif G.shuffle then sub = ""
    elseif cfg.attempts > 1 then sub = string.format("TRY %d/%d", G.next_attempt, cfg.attempts)
    else sub = "IS UP" end
    C.text(d, mid, name_y + 78 * k, sub, 18, C.alpha(T.label, enter), "centre", T.display)

    if C.ready_ok() then
        local a = 0.55 + 0.45 * math.abs(math.sin(C.now() * 0.004))
        C.text(d, mid, name_y + 112 * k, "Press A to drop in", 19, C.alpha(T.text, a), "centre", T.display)
    end
end

-- "GO" beim Start eines Versuchs
local function draw_go(d, k, W, H)
    local g = C.since("go")
    if not g or g > 700 then return end
    local f = g / 700
    local size = C.sz(84 + 36 * C.out_cubic(f))
    local a = 1 - f * f
    local y = H * 0.33 - size * k * 0.5
    C.text(d, W / 2, y, "GO", size, C.alpha(T.text, a), "centre", T.display)
    C.brush(d, k, W / 2 - 70 * k, W / 2 + 70 * k, y + size * k * 1.05, 12 * k, C.out_cubic(f * 3), a)
end

-- Konfetti beim Sieg: Teilchen fallen mit leichtem Pendeln, einmal erzeugt, 7 s lang
local CONFETTI = nil
local CONFETTI_MS = 7000
local function make_confetti()
    local colours = {T.signal, T.signal, T.label, T.text}
    CONFETTI = {}
    for i = 1, 60 do
        CONFETTI[i] = {
            x = math.random(), delay = math.random() * 1800, speed = 0.16 + math.random() * 0.2,
            sway = 10 + math.random() * 30, phase = math.random() * 6.3, size = 5 + math.random() * 7,
            colour = colours[math.random(1, #colours)],
        }
    end
end

local function draw_confetti(d, k, W, H, t)
    if not CONFETTI then make_confetti() end
    local fade = 1 - math.clamp((t - CONFETTI_MS + 1200) / 1200, 0, 1)
    for _, c in ipairs(CONFETTI) do
        local life = t - c.delay
        if life > 0 then
            local y = -20 * k + life * c.speed * H / 1000
            if y < H then
                local x = c.x * W + math.sin(life * 0.004 + c.phase) * c.sway * k
                local flip = math.abs(math.cos(life * 0.007 + c.phase))
                local w, h = c.size * k, c.size * k * (0.3 + 0.7 * flip)
                d:rect(C.P(x, y), C.P(x + w, y + h), {colour = C.alpha(c.colour, fade), fill = true})
            end
        end
    end
end

-- Ergebnis in der Mitte, ohne Kasten: Sieger groß mit Pinselstrich, darunter die Rangliste.
local function draw_results(d, k, W, H)
    local t = C.since("win") or 9999
    if t < CONFETTI_MS then draw_confetti(d, k, W, H, t) end
    local order = {}
    for p = 1, cfg.players do table.insert(order, p) end
    table.sort(order, function(a, b) return C.total_of(a) > C.total_of(b) end)
    local cx = W / 2
    local enter = C.out_cubic(t / 320)
    local y0 = H * 0.25 + (1 - enter) * 30 * k
    C.text(d, cx, y0, "FINAL", 18, C.alpha(T.label, enter), "centre", T.display)
    local title = C.name_of(order[1]) .. " wins"
    local pop = C.out_back((t - 150) / 500)
    local size = C.sz(54 * (0.75 + 0.25 * pop))
    C.text(d, cx, y0 + 28 * k + (54 - size) * k * 0.5, title, size,
        C.alpha(T.text, math.clamp((t - 150) / 200, 0, 1)), "centre", T.display)
    local tw = C.text_width(d, title, 54, T.display)
    C.brush(d, k, cx - tw / 2 - 12 * k, cx + tw / 2 + 12 * k, y0 + 88 * k, 11 * k, C.out_cubic((t - 300) / 400))
    local w = 300 * k
    for i, p in ipairs(order) do
        local a = math.clamp((t - 450 - i * 110) / 220, 0, 1)
        if a > 0 then
            local y = y0 + 120 * k + (i - 1) * 34 * k + (1 - a) * 10 * k
            local colour = C.alpha(i == 1 and T.text or T.muted, a)
            C.text(d, cx - w / 2, y, tostring(i), 22, C.alpha(T.label, a), "left", T.display)
            C.text(d, cx - w / 2 + 32 * k, y, C.name_of(p), 22, colour, "left", T.display)
            C.text(d, cx + w / 2, y, C.fmt(C.total_of(p)), 22, colour, "right", T.figure)
        end
    end
    C.text(d, cx, y0 + 132 * k + #order * 34 * k, "Double-tap select for a new game", 15, T.muted, "centre", T.body)
end

C.draw_card = draw_card
C.draw_go = draw_go
C.draw_results = draw_results
