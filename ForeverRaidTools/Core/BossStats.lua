-- BossStats.lua: kills, wipes, the fastest kill and the best wipe for each raid boss, counted from the game's encounter events.
local _, RT = ...

local BossStats = {}
RT.BossStats = BossStats

local TEXT_KILLS = "Kills %d (fastest %s)"
local TEXT_WIPES = "Wipes %d (best %d%%)"
local TEXT_WIPES_ONLY = "Wipes %d"
local SEPARATOR = "   "

local started

-- On a fight with several bosses, the one with the most health left is how far the pull got.
function BossStats.Left(units)
    local left
    for _, unit in ipairs(units or {}) do
        local percent = unit.remainingHealthPercent
        if percent and not issecretvalue(percent) and (not left or percent > left) then left = percent end
    end
    return left
end

function BossStats.Add(stats, success, seconds, left)
    if success then
        stats.kills = (stats.kills or 0) + 1
        if seconds and (not stats.fastest or seconds < stats.fastest) then stats.fastest = seconds end
    else
        stats.wipes = (stats.wipes or 0) + 1
        if left and (not stats.best or left < stats.best) then stats.best = left end
    end
end

function BossStats.Text(stats)
    if not stats then return nil end
    local parts = {}
    if stats.kills then parts[#parts + 1] = TEXT_KILLS:format(stats.kills, RT.RaidTools.Clock(stats.fastest or 0)) end
    if stats.wipes then
        parts[#parts + 1] = stats.best and TEXT_WIPES:format(stats.wipes, math.ceil(stats.best)) or TEXT_WIPES_ONLY:format(stats.wipes)
    end
    return #parts > 0 and table.concat(parts, SEPARATOR) or nil
end

function BossStats.For(encounterID)
    return BossStats.Text(RT.DB().bossStats[encounterID])
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, encounterID, _, _, _, success, units)
    if event == "ENCOUNTER_START" then
        started = RT.InRaidInstance() and GetTime() or nil
        return
    end
    if not started then return end
    local all = RT.DB().bossStats
    all[encounterID] = all[encounterID] or {}
    BossStats.Add(all[encounterID], success == 1, math.floor(GetTime() - started), BossStats.Left(units))
    started = nil
end)

RT.OnReady(function()
    RT.DB().bossStats = RT.DB().bossStats or {}
    events:RegisterEvent("ENCOUNTER_START")
    events:RegisterEvent("ENCOUNTER_END")
end)
