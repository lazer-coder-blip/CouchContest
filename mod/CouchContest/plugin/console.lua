-- Couch Contest – Konsolenbefehl "contest".
local C = require("ctx")
local G = C.G
local cfg = C.cfg

---------------------------------------------------------------------------------------------------
-- Konsole
---------------------------------------------------------------------------------------------------
local function onoff(v)
    if v == "on" or v == "an" or v == "1" then return true end
    if v == "off" or v == "aus" or v == "0" then return false end
    return nil
end

reskate.console.command("contest", "Couch Contest: local battles on one controller (contest help)", function(args)
    local sub = args[1] or "help"
    if sub == "start" then
        if not cfg.enabled then C.set_enabled(true) end
        if args[2] then cfg.players = math.clamp(math.floor(tonumber(args[2]) or cfg.players), 1, 8) end
        if args[3] then cfg.rounds = math.clamp(math.floor(tonumber(args[3]) or cfg.rounds), 0, 99) end
        C.save_cfg()
        C.start_game()
        reskate.console.print(string.format("%s started: %d %s, %s.", C.MODE_NAMES[cfg.mode], cfg.players,
            cfg.players == 1 and "player" or "players",
            cfg.rounds == 1 and "1 round" or (cfg.rounds > 0 and (cfg.rounds .. " rounds") or "endless")))
    elseif sub == "mode" then
        if (args[2] == "line" or args[2] == "spot") and not C.running() then cfg.mode = args[2]; C.save_cfg() end
        reskate.console.print("Mode: " .. C.MODE_NAMES[cfg.mode])
    elseif sub == "radius" then
        local v = tonumber(args[2])
        if v and not C.running() then cfg.spot_radius = math.clamp(v, 1, 10); C.save_cfg() end
        reskate.console.print(string.format("Spot size: %g m", cfg.spot_radius))
    elseif sub == "on" or sub == "off" then
        C.set_enabled(sub == "on")
    elseif sub == "names" or sub == "namen" then
        cfg.names = {}
        for i = 2, #args do cfg.names[i - 1] = string.sub(args[i], 1, 16) end
        if #args > 1 and not C.running() then cfg.players = math.clamp(#args - 1, 1, 8) end
        C.save_cfg()
        reskate.console.print("Names set.")
    elseif sub == "players" or sub == "spieler" then
        C.change_players((math.floor(tonumber(args[2]) or cfg.players)) - cfg.players)
    elseif sub == "rounds" or sub == "runden" then
        C.change_rounds((math.floor(tonumber(args[2]) or cfg.rounds)) - cfg.rounds)
    elseif sub == "attempts" then
        C.change_attempts((math.floor(tonumber(args[2]) or cfg.attempts)) - cfg.attempts)
        reskate.console.print("Attempts: " .. cfg.attempts)
    elseif sub == "time" then
        local key = cfg.mode == "spot" and "spot_time" or "time"
        cfg[key] = math.clamp(math.floor(tonumber(args[2]) or cfg[key]), 0, 600)
        C.save_cfg()
        reskate.console.print(C.MODE_NAMES[cfg.mode] .. " time: " .. C.time_label(cfg[key]))
    elseif sub == "skip" then
        C.skip()
    elseif sub == "stop" or sub == "reset" then
        C.stop_game()
        reskate.console.print("Battle ended.")
    elseif sub == "multi" then
        local v = onoff(args[2]); if v ~= nil then cfg.multiplier = v; C.save_cfg() end
        reskate.console.print("Multiplier: " .. (cfg.multiplier and "on" or "off"))
    elseif sub == "bailcount" then
        local v = onoff(args[2]); if v ~= nil then cfg.count_bailed = v; C.save_cfg() end
        reskate.console.print("Bailed lines count: " .. (cfg.count_bailed and "on" or "off"))
    elseif sub == "sound" then
        local v = onoff(args[2]); if v == nil then v = not cfg.sound end
        cfg.sound = v; C.save_cfg()
        reskate.console.print("Sound: " .. (cfg.sound and "on" or "off"))
    elseif sub == "hide" then
        C.toggle_hidden()
    elseif sub == "fps" then
        local v = onoff(args[2]); if v == nil then v = not cfg.fps end
        cfg.fps = v; C.save_cfg()
        reskate.console.print("Frame rate: " .. (cfg.fps and "on" or "off"))
    elseif sub == "status" then
        local ok, st = pcall(reskate.skater.state)
        local dist = C.spot_distance()
        reskate.console.print(string.format("%s, %s, phase %s, round %d, up: %s, attempt %d, HUD line %s, skater %s, spot: %s",
            cfg.enabled and "on" or "off", C.MODE_NAMES[cfg.mode], G.phase, G.round, C.name_of(G.current), G.attempt,
            C.fmt(G.live_value), tostring(ok and st or "?"), dist and string.format("%.1f m away", dist) or "none"))
    else
        reskate.console.print("contest start [players] [rounds] | mode line|spot | on | off | names A B C | players N | rounds N (0 = endless)")
        reskate.console.print("contest attempts N | time S (0 = off) | radius M | skip | reset | sound | hide | fps | status")
        reskate.console.print("contest multi on|off | bailcount on|off (line up to a bail counts, default on)")
    end
end, {
    {name = "start", args = "[players] [rounds]", help = "Start a battle"},
    {name = "mode", args = "line|spot", help = "Line Battle or Spot Battle"},
    {name = "radius", args = "<metres>", help = "Spot Battle: how close a combo must come to the set spot"},
    {name = "on", args = "", help = "Turn Couch Contest on"},
    {name = "off", args = "", help = "Turn Couch Contest off"},
    {name = "names", args = "<name> ...", help = "Set player names"},
    {name = "players", args = "<n>", help = "Number of players (1-8)"},
    {name = "rounds", args = "<n>", help = "Rounds (0 = endless)"},
    {name = "attempts", args = "<n>", help = "Attempts per player and round (1-9)"},
    {name = "time", args = "<seconds>", help = "Time per attempt in the current mode (0 = off)"},
    {name = "skip", args = "", help = "Skip the turn"},
    {name = "reset", args = "", help = "End the battle"},
    {name = "multi", args = "on|off", help = "Count the multiplier"},
    {name = "bailcount", args = "on|off", help = "Count bailed lines"},
    {name = "sound", args = "[on|off]", help = "Sound effects"},
    {name = "hide", args = "", help = "Scoreboard on/off"},
    {name = "fps", args = "[on|off]", help = "Show the frame rate"},
    {name = "status", args = "", help = "Show the state"},
})
