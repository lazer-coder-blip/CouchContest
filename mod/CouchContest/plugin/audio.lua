-- Couch Contest – Soundeffekte (WAVs in sfx/).
local C = require("ctx")
local cfg = C.cfg

---------------------------------------------------------------------------------------------------
-- Sound
---------------------------------------------------------------------------------------------------
-- Eigene Effekte als WAV in sfx/ (erzeugt mit tools/make_sfx.py).
local SFX = {bail = "sfx/bail.wav", time = "sfx/timeup.wav", tick = "sfx/tick.wav", go = "sfx/go.wav",
    ready = "sfx/ready.wav", best = "sfx/best.wav", win = "sfx/win.wav", spot = "sfx/spot.wav",
    round = "sfx/round.wav"}
local SFX_VOLUME = {bail = 0.85, time = 0.8, tick = 0.45, go = 0.75, ready = 0.55, best = 0.7, win = 0.85,
    spot = 0.7, round = 0.8}

local function sfx(name)
    if not cfg.sound then return end
    pcall(reskate.audio.play, SFX[name], {clear = true, volume = SFX_VOLUME[name] or 0.8})
end

C.SFX = SFX
C.sfx = sfx
