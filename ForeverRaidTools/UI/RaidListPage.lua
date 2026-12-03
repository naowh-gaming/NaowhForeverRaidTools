-- RaidListPage.lua: the Raid List tab of Tonight: when the Raid List window opens on its own, declared as a settings card.
local _, RT = ...

local RaidList, UI = RT.RaidList, RT.UI

local KEY = "Tonight/Raid List"
local LEAD = "A small shopping list of the consumables you want for raid night, counted in your bags and bank. Open it with /raidlist."

local function NotTimed()
    return RT.Settings().raidList.open ~= RaidList.OPEN_TIME
end

local GROUPS = {
    { title = "RAID LIST", note = "Shows how many of each you carry, red when you have none. In the window, + adds an item and right-click removes one.", rows = {
        { "dropdown", "open", "Open it", RaidList.OPENS },
        { "slider", "scale", "Window size (%)", 50, 200, 5 },
        { "dropdown", "day", "Day", RaidList.DAYS, hidden = NotTimed },
        { "slider", "hour", "Hour", 0, 23, 1, hidden = NotTimed },
        { "slider", "minute", "Minute", 0, 59, 1, hidden = NotTimed },
        { "button", "Open the list now", function() RaidList.Show() end, "Open" },
        { "button", "Put the preset list back", function() RaidList.ResetToPreset() end, "Reset" },
    } },
}

UI.DeclareGroups(KEY, RT.SettingsStore("raidList"), GROUPS)
RT.Window.AddPage("raidlist", "Raid List", { settings = KEY, lead = LEAD })
