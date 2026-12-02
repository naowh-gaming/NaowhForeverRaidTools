-- test-auraglows.lua: checks what each kind of glow asks the game to watch.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local env = setmetatable({
    CreateFrame = function() return { SetScript = function() end } end,
}, { __index = _G })
local RT = { Listen = function() end, OnReady = function() end }
local chunk = assert(loadfile("ForeverRaidTools/Display/AuraGlows.lua"))
setfenv(chunk, env)
chunk("ForeverRaidTools", RT)
local A = RT.AuraGlows

local filter, candidates = A.Trigger({ watch = "My dispels" })
eq(filter, "HARMFUL|RAID", "my dispels")
eq(candidates, nil, "my dispels need no extra filter")
eq(A.Trigger({ watch = "Any dispel" }), "HARMFUL|RAID_PLAYER_DISPELLABLE", "any dispel")
filter, candidates = A.Trigger({ watch = "Boss debuff" })
eq(filter, "HARMFUL", "boss debuffs are harmful")
eq(candidates.isBossAura, true, "and marked as boss auras")
filter, candidates = A.Trigger({ watch = "Buff by ID", spellIDs = "20707, 6203" })
eq(filter, "HELPFUL", "a buff by ID is helpful")
eq(candidates.includeSpellIDs[20707] and candidates.includeSpellIDs[6203], true, "with its spell IDs")
eq(A.Trigger({ watch = "Buff by ID", spellIDs = "" }), nil, "a buff glow with no IDs watches nothing")

local settings = { enabled = true }
local list = { { enabled = true, watch = "My dispels", spellIDs = "", size = 2, colour = { r = 1, g = 0.5, b = 0 } } }
local before = A.Signature(list, settings)
eq(A.Signature(list, settings), before, "the same setup gives the same signature")
list[1].colour.g = 0.6
eq(A.Signature(list, settings) ~= before, true, "a new colour changes it")

print(("test-auraglows: %d checks passed"):format(checks))
