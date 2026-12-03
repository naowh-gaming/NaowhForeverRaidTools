-- test-aurasounds.lua: checks the aura sound text form and what is registered with the game.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local settings = { enabled = true, raidOnly = true, channel = "SFX" }
local db = { auraSounds = {} }
local inRaid, inCombat, nextID = true, false, 0
local added, removed, listeners = {}, {}, {}
local fired = 0
local env = setmetatable({
    CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end, UnregisterEvent = function() end } end,
    InCombatLockdown = function() return inCombat end,
    Enum = { UnitAuraSoundTrigger = { Added = 0, ApplicationsIncreased = 1, Removed = 2 } },
    C_UnitAuras = {
        AddAuraSound = function(trigger, sound)
            if sound.spellID == 13 then return nil end
            nextID = nextID + 1
            added[#added + 1] = table.concat({ trigger, sound.unitToken, sound.spellID, sound.soundFileID, sound.outputChannel, sound.throttleSeconds }, " ")
            return nextID
        end,
        RemoveAuraSound = function(id) removed[#removed + 1] = id end,
    },
    wipe = function(t) for k in pairs(t) do t[k] = nil end end,
}, { __index = _G })
local RT = {
    DB = function() return db end,
    Settings = function() return { auraSounds = settings } end,
    InRaidInstance = function() return inRaid end,
    Listen = function(name, fn) listeners[name] = fn end,
    Fire = function() fired = fired + 1 end,
    OnReady = function() end,
}
local chunk = assert(loadfile("ForeverRaidTools/Core/AuraSounds.lua"))
setfenv(chunk, env)
chunk("ForeverRaidTools", RT)
local A = RT.AuraSounds

local entry = { spellID = 900101, event = "Stack gain", sound = "Bell", throttle = 2 }
eq(A.Line(entry), "aurasound:900101;on:Stack gain;sound:Bell;throttle:2;", "line")
local parsed = A.Parse(A.Line(entry) .. "\r\njunk\naurasound:5;on:Applied;sound:Nope;throttle:0;\naurasound:6;on:Later;sound:Bell;throttle:0;\naurasound:7;on:Removed;sound:Bell;throttle:9;\naurasound:8;on:Removed;sound:Alarm 1;throttle:0;")
eq(#parsed, 2, "unknown sounds, unknown events and long throttles are dropped")
eq(parsed[1].event .. parsed[1].sound .. parsed[1].throttle, "Stack gainBell2", "a line reads back")
eq(parsed[2].spellID, 8, "the last good line")
eq(parsed[1].boss, nil, "a line with no boss has none")
local bossLine = A.Line({ spellID = 18431, event = "Applied", sound = "Bell", throttle = 0, boss = "Onyxia" })
eq(bossLine, "aurasound:18431;on:Applied;sound:Bell;throttle:0;boss:Onyxia;", "a boss sound keeps its boss")
eq(A.Parse(bossLine)[1].boss, "Onyxia", "and reads it back")

A.Add(900101, "Applied", "Bell", 2)
eq(added[1], "0 player 900101 566564 SFX 2", "what the game is told")
eq(A.Status(db.auraSounds[1]), "on", "registered")
A.Add(900101, "Applied", "Alarm 1", 0)
eq(#db.auraSounds, 1, "the same spell and event replaces the row")
eq(removed[1], 1, "the old registration is removed first")
A.Add(13, "Removed", "Bell", 0)
eq(A.Status(db.auraSounds[2]), "rejected", "a sound the game refuses is marked")

inRaid = false
A.Apply()
eq(A.Status(db.auraSounds[1]), "off", "off outside raids")
settings.raidOnly = false
local before = #added
listeners.SettingsChanged()
eq(#added - before, 1, "a changed switch registers again")
before = #added
listeners.SettingsChanged()
eq(#added, before, "an unrelated settings change does nothing")

inCombat = true
fired = 0
A.Remove(db.auraSounds[2])
eq(#db.auraSounds, 1, "removed from the list in combat")
eq(fired, 1, "and the screen is told, so the row goes away")
before = #removed
A.Apply()
eq(#removed, before, "nothing is touched in combat")
inCombat = false

eq(A.Import(A.Export() .. "\naurasound:42;on:Removed;sound:Level up;throttle:1;"), 2, "import counts lines")
eq(#db.auraSounds, 2, "import replaces matching rows and adds new ones")

print(("test-aurasounds: %d checks passed"):format(checks))
