-- test-raidtools.lua: checks the Raid Tools helpers that need no game state.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local env = setmetatable({
    STANDARD_TEXT_FONT = "font",
    CreateFrame = function() return { SetScript = function() end } end,
}, { __index = _G })
local RT = { Display = {}, Comms = {}, Listen = function() end, OnReady = function() end }
local chunk = assert(loadfile("ForeverRaidTools/Core/RaidTools.lua"))
setfenv(chunk, env)
chunk("ForeverRaidTools", RT)
local T = RT.RaidTools

local words = T.Words(" inv, Invite ,, raid please ")
eq(words.inv, true, "keyword")
eq(words.invite, true, "keywords are lower case and trimmed")
eq(words["raid please"], true, "a keyword can be a phrase")
eq(next(T.Words("")), nil, "no keywords")
eq(next(T.Words(nil)), nil, "nil keywords")

eq(T.Clock(272), "4:32", "clock")
eq(T.Clock(59.2), "1:00", "clock rounds up")
eq(T.Clock(-3), "0:00", "clock never goes negative")

local names, officers = T.Words("Lumiel, ironhide skyfall"), { ["calder dawn"] = true }
eq(T.ShouldPromote({ rank = 0, name = "lumiel dawn", first = "lumiel" }, names, officers), true, "by first name")
eq(T.ShouldPromote({ rank = 0, name = "ironhide skyfall", first = "ironhide" }, names, officers), true, "by full name")
eq(T.ShouldPromote({ rank = 0, name = "ironhide other", first = "ironhide" }, names, officers), false, "a full name in the list does not match another surname")
eq(T.ShouldPromote({ rank = 0, name = "calder dawn", first = "calder" }, names, officers), true, "guild officer")
eq(T.ShouldPromote({ rank = 1, name = "lumiel dawn", first = "lumiel" }, names, officers), false, "already an assistant")
eq(T.ShouldPromote({ rank = 2, name = "lumiel dawn", first = "lumiel" }, names, officers), false, "the leader")
eq(T.ShouldPromote({ rank = 0, name = "nobody here", first = "nobody" }, names, officers), false, "someone not listed")

print(("test-raidtools: %d checks passed"):format(checks))
