-- ReadyCheck.lua: checks your gear, durability and assignments when a ready check starts and shows the result.
local _, RT = ...

local ReadyCheck = {}
RT.ReadyCheck = ReadyCheck

local Notes, Store, Display = RT.Notes, RT.Store, RT.Display

local SLOTS = {
    { 1, "Head" }, { 2, "Neck" }, { 3, "Shoulders" }, { 15, "Back" }, { 5, "Chest" }, { 9, "Wrists" },
    { 10, "Hands" }, { 6, "Waist" }, { 7, "Legs" }, { 8, "Feet" }, { 11, "Ring 1" }, { 12, "Ring 2" },
    { 13, "Trinket 1" }, { 14, "Trinket 2" }, { 16, "Main hand" },
}
local ENCHANTED = { [15] = true, [5] = true, [9] = true, [10] = true, [7] = true, [8] = true, [16] = true }

local TEXT_MISSING = "Missing: %s"
local TEXT_LOW = "Low item level: %s"
local TEXT_BARE = "No enchant: %s"
local TEXT_REPAIR = "Durability %d%%"
local TEXT_GROUP = "You are in group %s"
local TEXT_ALL_GOOD = "Ready check: nothing to report."

local function Gear(S, lines)
    local missing, low, bare = {}, {}, {}
    local worst = 100
    for i = 1, #SLOTS do
        local slot, name = SLOTS[i][1], SLOTS[i][2]
        local link = GetInventoryItemLink("player", slot)
        if not link then
            missing[#missing + 1] = name
        else
            local level = S.itemLevel > 0 and C_Item.GetDetailedItemLevelInfo(link)
            if level and level < S.itemLevel then low[#low + 1] = ("%s (%d)"):format(name, level) end
            if ENCHANTED[slot] then
                local enchant = link:match("item:%d+:(%d*)")
                if enchant == "" or enchant == "0" then bare[#bare + 1] = name end
            end
        end
        local current, maximum = GetInventoryItemDurability(slot)
        if current and maximum and maximum > 0 then worst = math.min(worst, current / maximum * 100) end
    end
    if S.missing and #missing > 0 then lines[#lines + 1] = TEXT_MISSING:format(table.concat(missing, ", ")) end
    if #low > 0 then lines[#lines + 1] = TEXT_LOW:format(table.concat(low, ", ")) end
    if S.enchants and #bare > 0 then lines[#lines + 1] = TEXT_BARE:format(table.concat(bare, ", ")) end
    if S.repair and worst < S.repairBelow then lines[#lines + 1] = TEXT_REPAIR:format(worst) end
end

local function Assignments(me, lines)
    local ignore = RT.Settings().ignoreEveryone
    for _, text in ipairs({ Store.PersonalText() or "", Store.SharedText() or "" }) do
        local assigns = Notes.Parse(text).assigns
        for i = 1, #assigns do
            if Notes.Matches(assigns[i].tag, me, ignore) then lines[#lines + 1] = assigns[i].text end
        end
    end
end

function ReadyCheck.Run()
    local S = RT.Settings().ready
    local me = RT.Engine.Me()
    local lines = {}
    Gear(S, lines)
    if S.group and me.group then lines[#lines + 1] = TEXT_GROUP:format(me.group:match("%d+")) end
    if S.assignments then Assignments(me, lines) end
    return lines
end

function ReadyCheck.Test()
    local lines = ReadyCheck.Run()
    Display.Notice(#lines > 0 and table.concat(lines, "\n") or TEXT_ALL_GOOD, RT.Settings().ready.seconds)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "READY_CHECK_FINISHED" then
        Display.HideNotice()
        return
    end
    local S = RT.Settings().ready
    if not S.enabled or not IsInRaid() then return end
    local lines = ReadyCheck.Run()
    if #lines > 0 then Display.Notice(table.concat(lines, "\n"), S.seconds) end
end)

RT.OnReady(function()
    events:RegisterEvent("READY_CHECK")
    events:RegisterEvent("READY_CHECK_FINISHED")
end)
