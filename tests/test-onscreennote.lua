-- test-onscreennote.lua: checks the lines the on-screen note shows.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local env = setmetatable({
    CreateFrame = function() return { SetScript = function() end } end,
    C_Spell = {
        GetSpellTexture = function(id) return id == 740 and 136041 or nil end,
        GetSpellName = function(id) return id == 740 and "Tranquility" or nil end,
    },
}, { __index = _G })
local RT = { OnReady = function() end, Listen = function() end, Display = {}, RaidTools = {} }
function RT.RaidTools.Clock(seconds) return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60) end
local chunk = assert(loadfile("ForeverRaidTools/Core/OnScreenNote.lua"))
setfenv(chunk, env)
chunk("ForeverRaidTools", RT)

local lines = RT.OnScreenNote.Lines({
    { phase = 2, time = 20, text = "Soak", tag = "me" },
    { phase = 1, time = 90, text = "Move", tag = "me" },
    { phase = 1, time = 45, spellID = 740, tag = "me" },
    { phase = 1, time = -5, text = "Pre-pot", tag = "me" },
    { phase = 1, time = 30, text = "Boss reminder", tag = "alert" },
}, { "Tank at the back" })
eq(#lines, 4, "assignment plus three lines; pre-pull and boss reminders left out")
eq(lines[1], "Tank at the back", "assignments first")
eq(lines[2], "0:45  |T136041:0|t Tranquility", "spell icon and name")
eq(lines[3], "1:30  Move", "in time order")
eq(lines[4], "P2 0:20  Soak", "later phases after, marked")

local many = {}
for i = 1, 30 do many[i] = { phase = 1, time = i, text = "x", tag = "me" } end
eq(#RT.OnScreenNote.Lines(many, {}), 15, "at most 15 lines")

print(("test-onscreennote: %d checks passed"):format(checks))
