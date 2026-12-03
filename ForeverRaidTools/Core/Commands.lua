-- Commands.lua: the /frt chat command.
local _, RT = ...

local Store, Engine, Comms, Display, Window = RT.Store, RT.Engine, RT.Comms, RT.Display, RT.Window

local TEXT_NOTHING = "No raid note is loaded."
local TEXT_CLEARED = "Raid note unloaded."
local HELP = {
    "/frt - open or close the window",
    "/frt test - run the loaded notes now; again to stop",
    "/frt move - unlock or lock the displays",
    "/frt send - send the loaded raid note to the group",
    "/frt clear - unload the raid note",
    "/frt break 5 - start a 5 minute break for the raid; 0 cancels",
    "/frt pull 10 - start a 10 second pull timer for the raid; 0 cancels",
    "/frt casts - for one minute, report casts by your target (a check for the interrupt display)",
    "/frt record - turn recording raid boss pulls on or off (they become the built-in boss times)",
}

RT.CommandHelp = HELP

local function Send()
    local text = Store.SharedText()
    if not text then
        RT.Print(TEXT_NOTHING)
        return
    end
    Comms.Send(text)
end

local function Clear()
    Store.Unload("shared")
    if IsInRaid() and RT.CanLead() then Comms.SendClear() end
    RT.Print(TEXT_CLEARED)
end

local function Move()
    if Display.IsUnlocked() then Display.Lock() else Display.Unlock() end
end

local function Help()
    for i = 1, #HELP do RT.Print(HELP[i]) end
end

local COMMANDS = { [""] = Window.Toggle, test = Engine.Test, move = Move, send = Send, clear = Clear, casts = RT.Interrupts.Probe,
    record = RT.Recorder.Toggle, pull = RT.RaidTools.Pull,
    ["break"] = RT.RaidTools.Break }

RT.OnReady(function()
    SLASH_FOREVERRAIDTOOLS1 = "/frt"
    SlashCmdList.FOREVERRAIDTOOLS = function(msg)
        local word, argument = strtrim(msg or ""):match("^(%S*)%s*(.*)$")
        local run = COMMANDS[strlower(word)] or Help
        run(argument)
    end
end)
