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
        reskate.console.print(string.format("Couch Contest started: %d players, %s.", cfg.players,
            cfg.rounds > 0 and (cfg.rounds .. " rounds") or "endless"))
    elseif sub == "on" or sub == "off" then
        C.set_enabled(sub == "on")
    elseif sub == "names" or sub == "namen" then
        cfg.names = {}
        for i = 2, #args do cfg.names[i - 1] = string.sub(args[i], 1, 16) end
        if #args > 1 and G.phase == "setup" then cfg.players = math.clamp(#args - 1, 1, 8) end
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
        cfg.time = math.clamp(math.floor(tonumber(args[2]) or cfg.time), 0, 600)
        C.save_cfg()
        reskate.console.print("Time: " .. C.time_label(cfg.time))
    elseif sub == "return" then
        if args[2] == "marker" or args[2] == "teleport" or args[2] == "off" then cfg.reset = args[2]; C.save_cfg() end
        reskate.console.print("Return to start: " .. cfg.reset)
    elseif sub == "skip" then
        C.skip()
    elseif sub == "stop" or sub == "reset" then
        C.stop_game()
        reskate.console.print("Couch Contest reset.")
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
        reskate.console.print(string.format("%s, phase %s, round %d, up: %s, attempt %d, HUD line %s, skater %s, start point: %s",
            cfg.enabled and "on" or "off", G.phase, G.round, C.name_of(G.current), G.attempt, C.fmt(G.live_value),
            tostring(ok and st or "?"), G.home and "set" or "none"))
    else
        reskate.console.print("contest start [players] [rounds] | on | off | names A B C | players N | rounds N (0 = endless)")
        reskate.console.print("contest attempts N | time S (0 = off) | return marker|teleport|off | skip | reset | sound | hide | fps | status")
        reskate.console.print("contest multi on|off | bailcount on|off (line up to a bail counts, default on)")
    end
end, {
    {name = "start", args = "[players] [rounds]", help = "Start a game"},
    {name = "on", args = "", help = "Turn Couch Contest on"},
    {name = "off", args = "", help = "Turn Couch Contest off"},
    {name = "names", args = "<name> ...", help = "Set player names"},
    {name = "players", args = "<n>", help = "Number of players (1-8)"},
    {name = "rounds", args = "<n>", help = "Rounds (0 = endless)"},
    {name = "attempts", args = "<n>", help = "Attempts per player and round (1-9)"},
    {name = "time", args = "<seconds>", help = "Time per attempt (0 = off)"},
    {name = "return", args = "marker|teleport|off", help = "How to return to the start before each attempt"},
    {name = "skip", args = "", help = "Skip the turn"},
    {name = "reset", args = "", help = "End the game"},
    {name = "multi", args = "on|off", help = "Count the multiplier"},
    {name = "bailcount", args = "on|off", help = "Count bailed lines"},
    {name = "sound", args = "[on|off]", help = "Sound effects"},
    {name = "hide", args = "", help = "Scoreboard on/off"},
    {name = "fps", args = "[on|off]", help = "Show the frame rate"},
    {name = "status", args = "", help = "Show the state"},
})
