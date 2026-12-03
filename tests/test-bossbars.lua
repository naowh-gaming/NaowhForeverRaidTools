-- test-bossbars.lua: checks the boss bars outside the game: which display each timeline event goes to, and the time text.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local function Widget()
    local w = { shownState = false, alpha = 1 }
    return setmetatable(w, { __index = function(_, key)
        if key == "Show" then return function(self) self.shownState = true end end
        if key == "Hide" then return function(self) self.shownState = false end end
        if key == "SetAlpha" then return function(self, a) self.alpha = a end end
        if key == "SetText" then return function(self, text) self.text = text end end
        if key == "SetParent" then return function(self, parent) self.parent = parent end end
        if key == "GetHeight" then return function() return 20 end end
        if key:match("^%l") then return nil end
        return function() return Widget() end
    end })
end

local timeline = {}
local settings = {
    bossBar = { enabled = true, hideBlizzard = false, grow = "Up", width = 260, height = 22, spacing = 2, size = 12,
        font = "Naowh", texture = "Naowh", icon = true, border = true,
        fill = { r = 0, g = 0, b = 1 }, ink = { r = 1, g = 1, b = 1 },
        back = { r = 0, g = 0, b = 0 }, fillUp = false, limit = 8, outline = "Thin", mono = false,
        showName = true, nameAlign = "Left", showTime = true, timeAlign = "Right", decimals = 3,
        iconSide = "Left", zoom = 8, iconGap = 0, roleIcons = true, dangerIcons = true },
    bossEmph = { enabled = true, at = 10, move = true, grow = "Down", width = 320, height = 32, spacing = 4, size = 16,
        font = "Naowh", texture = "Naowh", icon = true, border = true,
        fill = { r = 1, g = 0, b = 0 }, ink = { r = 1, g = 1, b = 1 } },
}
local anchors = { BossBar = Widget(), BossEmph = Widget() }
local db = { bossAbilities = {} }
local spoken = {}

local frames = {}
local env = setmetatable({
    CreateFrame = function()
        local f = Widget()
        frames[#frames + 1] = f
        return f
    end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    issecretvalue = function() return false end,
    Enum = {
        StatusBarInterpolation = { Immediate = 0 },
        StatusBarTimerDirection = { RemainingTime = 1 },
        EncounterTimelineEventState = { Active = 0, Paused = 1 },
        EncounterTimelineViewType = { None = 0 },
    },
    C_EncounterTimeline = {
        GetSortedEventList = function(_, _, _, excludeHidden)
            local ids = {}
            if excludeHidden ~= false then return ids end
            for id in pairs(timeline) do ids[#ids + 1] = id end
            table.sort(ids, function(a, b) return timeline[a].left < timeline[b].left end)
            return ids
        end,
        GetEventTimeRemaining = function(id) return timeline[id].left end,
        GetEventState = function(id) return timeline[id].state or 0 end,
        GetEventInfo = function(id) return { spellName = timeline[id].name, spellID = timeline[id].spell, iconFileID = 1 } end,
        SetEventIconTextures = function() end,
        GetEventTimer = function() return {} end,
        HasAnyEvents = function() return next(timeline) ~= nil end,
    },
}, { __index = _G })

local RT = {
    Settings = function() return settings end,
    Display = {
        Border = function() return Widget() end,
        Anchor = function(kind) return anchors[kind] end,
        IsUnlocked = function() return false end,
        Speak = function(text) spoken[#spoken + 1] = text end,
        Count = function(n) spoken[#spoken + 1] = tostring(n) end,
        PlaySound = function(name) spoken[#spoken + 1] = "sound " .. name end,
    },
    DB = function() return db end,
    Media = { Font = function() return "font" end, Texture = function() return "texture" end,
        Flags = function(flags) return flags end },
    Listen = function() end,
    OnReady = function() end,
    InRaidInstance = function() return true end,
}
local chunk = assert(loadfile("ForeverRaidTools/Display/BossBars.lua"))
setfenv(chunk, env)
chunk("ForeverRaidTools", RT)
local B = RT.BossBars

local function Bars(kind)
    local out = {}
    for _, f in ipairs(frames) do
        if f.parent == anchors[kind] and f.shownState then out[#out + 1] = f.name.text end
    end
    table.sort(out)
    return table.concat(out, ",")
end

eq(B.TimeText(0), "", "nothing at zero")
eq(B.TimeText(2.44), "2.4", "tenths under three seconds")
eq(B.TimeText(12.2), "13", "whole seconds rounded up")
eq(B.TimeText(83), "1:23", "minutes past a minute")

timeline[1] = { name = "Cleave", left = 40 }
timeline[2] = { name = "Bomb", left = 8 }
timeline[3] = { name = "Breath", left = 25, state = 1 }
eq(B.Update(), true, "events keep the bars running")
eq(Bars("BossBar"), "Breath,Cleave", "far events on the normal display")
eq(Bars("BossEmph"), "Bomb", "an event under the threshold is emphasized")

local breath
for _, f in ipairs(frames) do
    if rawget(f, "parent") and f.name.text == "Breath" then breath = f end
end
eq(breath.alpha, 0.5, "a paused event is dimmed")

timeline[1].left = 9.5
B.Update()
eq(Bars("BossEmph"), "Bomb,Cleave", "a bar moves when it crosses the threshold")

timeline[2] = nil
B.Update()
eq(Bars("BossEmph"), "Cleave", "a finished event's bar goes away")

settings.bossEmph.move = false
B.Update()
eq(Bars("BossEmph"), "", "with own spot off emphasized bars stay with the others")
eq(Bars("BossBar"), "Breath,Cleave", "on the normal display")
settings.bossEmph.move = true

settings.bossEmph.enabled = false
B.Update()
eq(Bars("BossEmph"), "", "with emphasis off nothing moves")
eq(Bars("BossBar"), "Breath,Cleave", "every bar stays on the normal display")
settings.bossEmph.enabled = true

settings.bossBar.limit = 1
B.Update()
eq(Bars("BossBar"), "Breath", "the bar limit keeps only the soonest")
settings.bossBar.limit = 8

timeline = {}
B.Update()
db.bossAbilities[100] = { off = true }
db.bossAbilities[200] = { noEmph = true, countdown = 3, sound = "Bell" }
timeline[4] = { name = "Hidden", left = 20, spell = 100 }
timeline[5] = { name = "Quiet", left = 5, spell = 200 }
B.Update()
eq(Bars("BossBar"), "Quiet", "an ability switched off gets no bar, and one kept out of emphasis stays normal")
eq(spoken[1], "sound Bell", "its sound plays once it is within the emphasize time")
timeline[5].left = 2.5
B.Update()
eq(spoken[2], "3", "and it counts down its last seconds")

timeline = {}
eq(B.Update(), false, "an empty timeline stops the bars")
eq(Bars("BossBar"), "", "and hides them")

print(("test-bossbars: %d checks passed"):format(checks))
