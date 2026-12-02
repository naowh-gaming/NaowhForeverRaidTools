-- test-readycheck.lua: checks the ready-check results with the game API stubbed.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local gear = {}
for slot = 1, 16 do gear[slot] = { link = "|Hitem:100:55:0|h[x]|h", level = 60, cur = 100, max = 100 } end
local settings = { ignoreEveryone = false, ready = {
    enabled = true, missing = true, itemLevel = 0, enchants = false, repair = true, repairBelow = 40,
    group = true, assignments = true, seconds = 15,
} }
local me = { name = "sablewood", role = "healer", group = "group2" }
local shared = "EncounterID:1;Name:a\nassign:Soak left;tag:group2\nassign:Soak right;tag:group3"

local env = setmetatable({
    CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end,
    GetInventoryItemLink = function(_, slot) return gear[slot] and gear[slot].link end,
    GetInventoryItemDurability = function(slot) if gear[slot] then return gear[slot].cur, gear[slot].max end end,
    C_Item = { GetDetailedItemLevelInfo = function() return 60 end },
}, { __index = _G })

local RT = {
    Notes = nil,
    Store = { SharedText = function() return shared end, PersonalText = function() return nil end },
    Display = {},
    Settings = function() return settings end,
    Engine = { Me = function() return me end },
    OnReady = function() end,
}
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk("ForeverRaidTools", RT)
end
Load("ForeverRaidTools/Core/Notes.lua")
Load("ForeverRaidTools/Core/ReadyCheck.lua")
local Run = RT.ReadyCheck.Run

local lines = Run()
eq(table.concat(lines, "|"), "You are in group 2|Soak left", "a geared player only sees group and assignment")

gear[2], gear[13] = nil, nil
gear[5].cur = 10
lines = Run()
eq(lines[1], "Missing: Neck, Trinket 1", "empty slots")
eq(lines[2], "Durability 10%", "worst durability")
settings.ready.missing, settings.ready.repair = false, false
eq(#Run(), 2, "checks can be turned off")

settings.ready.itemLevel = 61
eq(Run()[1]:find("Low item level: Head (60)", 1, true), 1, "item level under the minimum")
settings.ready.itemLevel = 0
settings.ready.enchants = true
eq(#Run(), 2, "enchanted gear passes")
gear[15].link = "|Hitem:100::0|h[x]|h"
gear[16].link = "|Hitem:100:0:0|h[x]|h"
eq(Run()[1], "No enchant: Back, Main hand", "missing enchants")
settings.ready.enchants = false

settings.ready.group, settings.ready.assignments = false, false
eq(#Run(), 0, "everything off reports nothing")

print(("test-readycheck: %d checks passed"):format(checks))
