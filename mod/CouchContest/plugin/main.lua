-- Couch Contest: lokale Battles für mehrere Spieler an einem Controller (ReSkate-Plugin, Oberfläche
-- auf Englisch). Hervorgegangen aus "Regale"; Plan für den Ausbau in PLAN.md.
--
-- Mehrere Spieler teilen sich einen Skater. Nach jedem Versuch ist der nächste Spieler dran; eine
-- Runde hat einstellbar viele Versuche je Spieler, jede Runde beginnt ein zufällig gezogener Spieler. Ein
-- Versuch endet bei Sturz (bail), Absteigen vom Board (zählt wie ein Sturz), Rückkehr zum Session-Marker oder wenn die Zeit abläuft (dann setzt das
-- Spiel den Skater zum Session-Marker zurück). Jeder Versuch beginnt erst auf Knopfdruck (A bzw. Kreuz).
-- Gewertet wird je Spieler und Runde die beste Line aus seinen Versuchen (reskate.score.current); eine
-- Line, in der man stürzt, zählt bis zum Sturz.
--
-- Bedienung: Select (Back) zweimal schnell drücken öffnet das Couch Contest-Menü (bzw. schaltet Couch Contest
-- wieder an); einmal tippen (Karte) und halten (Replay-Editor) gehen weiter ans Spiel. Außerdem
-- Strg+F5 und die Konsole ("contest ...").
--
-- Module (require löst Pfade relativ zu diesem Ordner auf, jedes läuft einmal). Sie teilen sich den
-- Table aus ctx.lua: jedes trägt am Ende ein, was andere brauchen (C.name = name).
--   settings      Einstellungen cfg, Laden/Speichern, Spielernamen
--   core/state    Spielzustand G, Zeit, Zahlenformat, Phasen
--   audio         Soundeffekte
--   core/marker   Startpunkt, Rücksprung zum Session-Marker
--   core/game     Ablauf (Runden, Versuche), Line-Wertung, Spielereignisse
--   core/input    Controller: Tastensperre, Tastendruck fürs Spiel, Select-Doppeltipp, Karte (A)
--   ui/tokens     Design-Tokens und Zeichen-Helfer (Stil des skate.-HUDs)
--   ui/hud        HUD-Spalte unten links, rote Ränder, Hinweise
--   ui/cards      Karte vor dem Versuch, GO, Ergebnis
--   ui/menu       Menü, Bildschirmtastatur, Regel-Aktionen
--   console       Konsolenbefehl "contest"
-- Hier bleiben nur das Laden, das Zeichnen und die Bildratenmessung.

local C = require("ctx")
require("settings")
require("core/state")
require("audio")
require("core/marker")
require("core/game")
require("ui/tokens")
require("core/input")
require("ui/hud")
require("ui/cards")
require("ui/menu")
require("console")
local G = C.G
local M = C.M
local cfg = C.cfg

---------------------------------------------------------------------------------------------------
-- Zeichnen und Bildrate
---------------------------------------------------------------------------------------------------
-- Bildrate: gezeichnete Bilder je Sekunde; alle 10 s ein Eintrag im ReSkate-Log (Durchschnitt und
-- längstes Einzelbild), damit sich die Leistung ohne Zusatzwerkzeug messen lässt.
local fps = {frames = 0, since = nil, last = nil,
    log_frames = 0, log_since = nil, log_worst = 0}
local function count_frame()
    local t = C.now()
    if fps.last then
        local dt = t - fps.last
        if dt > fps.log_worst then fps.log_worst = dt end
    end
    fps.last = t
    fps.frames = fps.frames + 1
    fps.log_frames = fps.log_frames + 1
    if not fps.since then fps.since, fps.log_since = t, t end
    if t - fps.since >= 1000 then
        C.fps_value = fps.frames * 1000 / (t - fps.since)
        fps.frames, fps.since = 0, t
    end
    if t - fps.log_since >= 10000 then
        reskate.log(string.format("Couch Contest FPS: %.1f average, longest frame %d ms",
            fps.log_frames * 1000 / (t - fps.log_since), math.floor(fps.log_worst + 0.5)))
        fps.log_frames, fps.log_since, fps.log_worst = 0, t, 0
    end
end

reskate.on("draw", function(d)
    count_frame()
    local size = d:size()
    local W, H = size.x, size.y
    local k = H / 1080
    if not cfg.enabled then C.draw_note(d, k, W, H); return end
    C.draw_edge_flash(d, k, W, H)
    local ph = G.phase
    -- Außerhalb eines Battles ist das HUD frei (nur Hinweise und das Menü)
    if C.running() then
        C.draw_spot(d, k)
        if not cfg.hidden and not (G.fx.note and C.now() - G.fx.note < (G.note_ms or 1800)) then
            C.draw_stack(d, k, W, H)
            C.draw_miss(d, k, W, H)
        end
    end
    if not M.open then
        if ph == "ready" then C.draw_card(d, k, W, H)
        elseif ph == "pick" then C.draw_pick(d, k, W, H)
        elseif ph == "round_end" then C.draw_round_end(d, k, W, H)
        elseif ph == "over" then C.draw_results(d, k, W, H) end
        C.draw_go(d, k, W, H)
    end
    C.draw_note(d, k, W, H)
    if M.open then C.draw_menu(d, k, W, H) end
end)

C.load_cfg()

-- Sounds im Hintergrund vorladen, damit das erste Abspielen keinen Tick überzieht
for _, path in pairs(C.SFX) do
    pcall(reskate.audio.preload, path, function(ok, why)
        if not ok then reskate.log("Couch Contest: sound " .. path .. " not loaded: " .. tostring(why), "warn") end
    end)
end

-- Einmal beim Laden zeigen, wie man an das Menü kommt
if cfg.enabled then G.note, G.note_ms, G.fx.note = "Couch Contest: double-tap select", 6000, C.now() end

reskate.log("Couch Contest loaded")

-- Nur für test/sim.lua: im Spiel ist CONTEST_EXPOSE nicht gesetzt.
if CONTEST_EXPOSE then CONTEST_EXPOSE(G, cfg, M) end
