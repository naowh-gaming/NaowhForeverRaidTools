-- test-engine.lua: checks what the engine schedules for a pull, with the game API stubbed.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local handler, timers, shown, instanceType = nil, {}, {}, "raid"
local fired
local bars, barsCancelled = {}, false
local env = setmetatable({
    CreateFrame = function()
        return { SetScript = function(_, _, fn) handler = fn end, RegisterEvent = function() end }
    end,
    C_Timer = { NewTimer = function(delay, fn)
        local timer = { delay = delay, fn = fn, Cancel = function(self) self.cancelled = true end }
        timers[#timers + 1] = timer
        return timer
    end },
    C_SpecializationInfo = { GetSpecialization = function() return 3 end, GetSpecializationInfo = function() return 105 end },
    UnitClass = function() return "Druid", "DRUID", 11 end,
    UnitGroupRolesAssigned = function() return "HEALER" end,
    UnitName = function() return "Sablewood" end,
    GetUnitName = function() return "Sablewood Skywolf" end,
    IsInRaid = function() return true end,
    GetNumGroupMembers = function() return 2 end,
    GetRaidRosterInfo = function(i) return i == 1 and "Ironhide" or "Sablewood", 0, i end,
    GetInstanceInfo = function() return "Frozen Vault", instanceType end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end end,
    C_EncounterTimeline = {
        AddScriptEvent = function(info) bars[#bars + 1] = info end,
        CancelAllScriptEvents = function() barsCancelled = true end,
    },
    C_Spell = { GetSpellTexture = function(id) return id == 18435 and 135801 or nil end },
}, { __index = _G })

local settings = { usePersonal = true, useShared = true, spellDuration = 10, textDuration = 10 }
local shared = table.concat({
    "EncounterID:9001;Name:a;Difficulty:Heroic",
    "time:-5;tag:everyone;text:Pre-pot;",
    "time:4;tag:everyone;text:Early;",
    "time:50;tag:everyone;text:Spread;",
    "time:60;tag:Ironhide;spellid:871;",
    "time:116;tag:group2;spellid:740;dur:6;",
    "time:12;ph:2;tag:healer;text:Big heals;",
    "EncounterID:9002;Name:b;Difficulty:Heroic",
    "time:30;tag:everyone;text:Other boss;",
}, "\n")
local personal = "EncounterID:9001;Name:mine\ntime:50;tag:everyone;text:Spread;\ntime:70;tag:Sablewood;text:Rejuv;"

local loadedPersonal
local RT = {
    BossTimes = {},
    Display = {
        Show = function(reminder, duration) shown[#shown + 1] = { reminder = reminder, duration = duration } end,
        Clear = function() shown.cleared = true end,
        IsUnlocked = function() return false end,
        Lock = function() end,
    },
    Store = {
        SharedText = function() return shared end,
        PersonalText = function() return personal end,
        AutoLoadFor = function(encounterID, specID) return encounterID == 9002 and specID == 105 and 7 or nil end,
        LoadedID = function() return loadedPersonal end,
        Load = function(_, id) loadedPersonal = id end,
    },
    Settings = function() return settings end,
    Alerts = { For = function() return {} end },
    Nicknames = { Tag = function() return nil end },
    Print = function() end,
    Fire = function(name) fired = name end,
    OnReady = function(fn) fn() end,
    InRaidInstance = function() return instanceType == "raid" end,
    BareName = function(name) return name:lower() end,
    Roster = function()
        return { { name = "ironhide", first = "ironhide", subgroup = 1 }, { name = "sablewood skywolf", first = "sablewood", subgroup = 2 } }
    end,
}
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk("ForeverRaidTools", RT)
end
Load("ForeverRaidTools/Core/Notes.lua")
Load("ForeverRaidTools/Core/Engine.lua")

local function Pending()
    local byDelay, count = {}, 0
    for i = 1, #timers do
        if not timers[i].cancelled then
            byDelay[timers[i].delay] = true
            count = count + 1
        end
    end
    return byDelay, count
end

eq(RT.Engine.Me().group, "group2", "group comes from the roster")
eq(RT.Engine.Me().range, "ranged", "healers are ranged")

handler(nil, "ENCOUNTER_START", 9001)
local byDelay, count = Pending()
eq(#shown, 1, "a reminder 4 seconds in shows at the pull")
eq(shown[1].duration, 4, "and counts down from 4")
eq(count, 3, "Spread once, Rejuv and Tranquility are queued")
eq(byDelay[40], true, "Spread appears 10 seconds early")
eq(byDelay[60], true, "Rejuv appears 10 seconds early")
eq(byDelay[110], true, "dur overrides the default lead")

timers[1].fn()
eq(#shown, 2, "a timer shows its reminder")
eq(shown[2].duration, 10, "with the lead as its duration")

handler(nil, "ENCOUNTER_END", 9001)
eq(select(2, Pending()), 0, "the end of the fight cancels everything")
eq(shown.cleared, true, "and clears the displays")

handler(nil, "START_PLAYER_COUNTDOWN", "guid", 10)
count = select(2, Pending())
eq(count, 0, "pre-pot is due inside its lead, so it shows now")
eq(shown[#shown].duration, 5, "counting down to 5 seconds before the pull")
local before = #shown
RT.Engine.pullBoss = 9002
handler(nil, "START_PLAYER_COUNTDOWN", "guid", 10)
eq(#shown, before, "with another boss picked on the Timeline, this boss's pre-pull reminder stays quiet")
handler(nil, "ENCOUNTER_END", 9002, "b", 15, 20, 0)
eq(RT.Engine.pullBoss, 9002, "a wipe keeps the boss picked on the Timeline")
handler(nil, "ENCOUNTER_END", 9002, "b", 15, 20, 1)
eq(RT.Engine.pullBoss, nil, "killing it clears the pick, so the next boss gets its pre-pull reminders")

handler(nil, "ENCOUNTER_START", 9002)
eq(loadedPersonal, 7, "the personal note set to this boss and spec loads at the pull")
byDelay, count = Pending()
eq(count, 1, "the other boss only has its own reminder")
eq(byDelay[20], true, "at its own time")
handler(nil, "ENCOUNTER_END", 9002)

handler(nil, "ENCOUNTER_START", 9001)
byDelay = Pending()
eq(byDelay[2], nil, "phase 2 has no start time, so it is not queued")
handler(nil, "ENCOUNTER_END", 9001)
shared = shared:gsub("time:12;ph:2;", "phase:2;at:100;\ntime:12;ph:2;")
handler(nil, "ENCOUNTER_START", 9001)
byDelay = Pending()
eq(byDelay[102], true, "phase 2 reminders run from the phase's start time in the timings")
handler(nil, "ENCOUNTER_END", 9001)
local withPhase = shared
shared = shared:gsub("phase:2;at:100;", "cast:c1;ph:1;time:5;dur:2;")
personal = personal .. "\nphase:2;at:80;"
handler(nil, "ENCOUNTER_START", 9001)
eq(Pending()[82], true, "a shared note with casts but no phases falls through to the personal phase times")
handler(nil, "ENCOUNTER_END", 9001)
shared = withPhase

instanceType = "party"
handler(nil, "ENCOUNTER_START", 9001)
eq(select(2, Pending()), 0, "nothing runs in a dungeon")

instanceType = "raid"
RT.Engine.Test()
eq(RT.Engine.IsTesting(), true, "a test is running")
local longest
for i = 1, #timers do
    if not timers[i].cancelled and (not longest or timers[i].delay > longest.delay) then longest = timers[i] end
end
eq(longest.delay, 117, "the test ends a second after its last reminder")
longest.fn()
eq(RT.Engine.IsTesting(), false, "a finished test clears itself")
eq(fired, "TestEnded", "and says so")
fired = nil
RT.Engine.Test()
eq(RT.Engine.IsTesting(), true, "so the next press starts a new test")
RT.Engine.Test()
eq(RT.Engine.IsTesting(), false, "and pressing again stops it")
eq(fired, "TestEnded", "stopping also says so")

local demo = { encounter = 9001, abilities = { 1, 2 } }
eq(RT.Engine.TestPull(demo), true, "a test pull starts")
eq(fired, "TestPullStarted", "and says so")
eq(RT.Engine.IsTestPull() and RT.Engine.IsTesting(), true, "it counts as a test")
eq(#bars, 2, "with no casts on the Timeline, each ability's first made-up cast inside 30 seconds is on the boss timeline at once")
eq(bars[1].duration .. "/" .. bars[2].duration, "8/14", "counting down to when it lands")
eq(bars[2].iconFileID, 134400, "a spell with no icon gets the question mark")
local later
for i = 1, #timers do
    if not timers[i].cancelled and timers[i].delay == 23 then later = timers[i] end
end
later.fn()
eq(bars[3].spellID .. "/" .. bars[3].duration, "1/30", "later casts join the timeline 30 seconds before they land")
RT.Engine.Stop()
eq(barsCancelled and not RT.Engine.IsTestPull(), true, "stopping clears the boss timeline")

bars = {}
shared = shared:gsub("phase:2;at:100;", "phase:2;at:100;\nrow:c1;name:Adds;\ncast:c1;ph:1;time:5;dur:2;\ncast:18435;ph:2;time:5;dur:2;\ncast:18435;ph:1;time:0;dur:2;")
RT.Engine.TestPull(demo)
eq(#bars, 0, "with casts on the Timeline only those are used; custom rows and casts at the pull have nothing to count down")
for i = 1, #timers do
    if not timers[i].cancelled and timers[i].delay == 75 then later = timers[i] end
end
later.fn()
eq(bars[1].spellID .. "/" .. bars[1].iconFileID, "18435/135801", "a phase 2 cast shows from the phase's start time")
RT.Engine.Stop()

print(("test-engine: %d checks passed"):format(checks))
