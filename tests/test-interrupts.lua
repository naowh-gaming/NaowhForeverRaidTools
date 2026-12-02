-- test-interrupts.lua: checks the kick rotation logic with the game API stubbed.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local env = setmetatable({
    STANDARD_TEXT_FONT = "font",
    CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end,
    UnitName = function() return "Quillon" end,
}, { __index = _G })
local shared = "EncounterID:1;Name:a\nintstart\nGrimtusk Quillon Sorrel\nBrisa Kestrel\nintend"
local RT = {
    Store = { SharedText = function() return shared end, PersonalText = function() return nil end },
    Display = {},
    Nicknames = { Tag = function() return "kes" end },
    Listen = function() end,
    OnReady = function() end,
}
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk("ForeverRaidTools", RT)
end
Load("ForeverRaidTools/Core/Notes.lua")
Load("ForeverRaidTools/Core/Interrupts.lua")
local I = RT.Interrupts

local rotation, index = I.Rotation()
eq(table.concat(rotation, " "), "Grimtusk Quillon Sorrel", "my kick group")
eq(index, 2, "my place in it")
eq(I.Find({ { "A", "B" } }, "c"), nil, "not in any group")

local state = I.State(rotation, index, 0)
eq(state.name, "Grimtusk", "first cast goes to the first kicker")
eq(state.mine, false, "not me")
eq(state.next, true, "I am next")
state = I.State(rotation, index, 1)
eq(state.mine, true, "second cast is mine")
eq(state.next, false, "and I am not also next")
state = I.State(rotation, index, 2)
eq(state.name, "Sorrel", "third cast")
eq(state.next, false, "after me is not before me")
eq(I.State(rotation, index, 3).name, "Grimtusk", "the rotation wraps")
eq(I.State({ "Quillon" }, 1, 5).mine, true, "a one-player group is always that player")
eq(I.State({ "Quillon" }, 1, 5).next, false, "and never shows as next")

print(("test-interrupts: %d checks passed"):format(checks))
