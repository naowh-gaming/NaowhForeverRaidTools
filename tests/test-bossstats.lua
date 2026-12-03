-- test-bossstats.lua: checks the kill and wipe counting.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local env = setmetatable({
    CreateFrame = function() return { SetScript = function() end } end,
    issecretvalue = function(value) return value == "secret" end,
}, { __index = _G })
local RT = { OnReady = function() end, RaidTools = {} }
function RT.RaidTools.Clock(seconds) return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60) end
local chunk = assert(loadfile("ForeverRaidTools/Core/BossStats.lua"))
setfenv(chunk, env)
chunk("ForeverRaidTools", RT)
local B = RT.BossStats

eq(B.Left({ { remainingHealthPercent = 0 }, { remainingHealthPercent = 42 } }), 42, "the boss with the most left")
eq(B.Left({ { remainingHealthPercent = "secret" } }), nil, "a hidden value is skipped")
eq(B.Left(nil), nil, "no units")

local stats = {}
eq(B.Text(nil), nil, "never pulled")
B.Add(stats, false, 120, 60)
B.Add(stats, false, 200, 12.4)
B.Add(stats, false, 30, nil)
eq(B.Text(stats), "Wipes 3 (best 13%)", "wipes and the lowest health left")
B.Add(stats, true, 300)
B.Add(stats, true, 272)
eq(stats.fastest, 272, "fastest kill")
eq(B.Text(stats), "Kills 2 (fastest 4:32)   Wipes 3 (best 13%)", "kills and wipes")
local fresh = {}
B.Add(fresh, false, 10, nil)
eq(B.Text(fresh), "Wipes 1", "a wipe with no health left known")

print(("test-bossstats: %d checks passed"):format(checks))
