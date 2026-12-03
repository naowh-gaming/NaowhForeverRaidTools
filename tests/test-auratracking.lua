-- test-auratracking.lua: checks the parts of aura tracking that need no game frames.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local env = setmetatable({
    STANDARD_TEXT_FONT = "font",
    CreateFrame = function() return { SetScript = function() end } end,
}, { __index = _G })
local RT = { Listen = function() end, OnReady = function() end }
local chunk = assert(loadfile("ForeverRaidTools/Display/AuraTracking.lua"))
setfenv(chunk, env)
chunk("ForeverRaidTools", RT)
local A = RT.AuraTracking

eq(A.Filter({ kind = "Debuffs" }), "HARMFUL", "debuffs")
eq(A.Filter({ kind = "Buffs" }), "HELPFUL", "buffs")
eq(A.Filter({ kind = "Buffs", mine = true }), "HELPFUL|PLAYER", "only mine")
eq(A.Filter({ kind = "Boss debuffs" }), "HARMFUL", "boss debuffs are debuffs")
eq(A.Candidates({ kind = "Boss debuffs", spellIDs = "12" }).isBossAura, true, "boss debuffs pick boss auras, not IDs")
eq(A.Candidates({ kind = "Buffs", spellIDs = "12" }).includeSpellIDs[12], true, "buffs pick by spell ID")
eq(A.Candidates({ kind = "Debuffs", spellIDs = "" }), nil, "no IDs means every aura")

eq(A.SpellIDs(""), nil, "no spell IDs means no filter")
eq(A.SpellIDs(nil), nil, "nil spell IDs")
local ids = A.SpellIDs("900101, 900104 x 12")
eq(ids[900101] and ids[900104] and ids[12], true, "spell IDs are read from any separator")

local settings = { enabled = true, raidOnly = true }
local list = { { name = "A", enabled = true, unit = "Player", kind = "Debuffs", mine = false, spellIDs = "", max = 6, size = 40, grow = "Right", x = 0, y = 0 } }
local before = A.Signature(list, settings)
eq(A.Signature(list, settings), before, "the same setup gives the same signature")
list[1].size = 41
eq(A.Signature(list, settings) ~= before, true, "a changed field changes it")
list[1].size = 40
settings.raidOnly = false
eq(A.Signature(list, settings) ~= before, true, "a changed switch changes it")

print(("test-auratracking: %d checks passed"):format(checks))
