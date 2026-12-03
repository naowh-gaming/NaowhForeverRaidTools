-- ReadyPage.lua: the Ready Check tab: which checks run on you when a ready check starts, declared as settings cards.
local _, RT = ...

local ReadyCheck, UI = RT.ReadyCheck, RT.UI

local KEY = "Raid Leader/Ready Check"
local LEAD = "What gets checked on you when a ready check starts in a raid. Results show in one block of text."

local GROUPS = {
    { title = "ON A READY CHECK", rows = {
        { "toggle", "enabled", "Run these checks" },
        { "toggle", "group", "Show my group number" },
        { "toggle", "assignments", "Show my assignments from the reminders" },
        { "slider", "seconds", "Keep the text up for (seconds)", 5, 40, 1 },
        { "button", "Test now", function() ReadyCheck.Test() end, "Test" },
    } },
    { title = "GEAR", rows = {
        { "toggle", "missing", "Empty gear slots" },
        { "slider", "itemLevel", "Minimum item level (0 = off)", 0, 200, 1 },
        { "toggle", "enchants", "Missing enchants" },
        { "toggle", "repair", "Low durability" },
        { "slider", "repairBelow", "Warn below (%)", 5, 100, 5 },
    } },
    { title = "TEXT DISPLAY", store = "notice", note = "Move it with Size and Move.", rows = {
        { "font", "font", "Font" },
        { "slider", "size", "Font size", 10, 40, 1 },
        { "colour", "colour", "Text colour" },
        { "backing", "back", "Background texture" },
        { "colour", "backColour", "Background colour" },
    } },
}

UI.DeclareGroups(KEY, RT.SettingsStore("ready"), GROUPS)
RT.Window.AddPage("ready", "Ready Check", { settings = KEY, lead = LEAD })
