-- Recorder.lua: writes down what the game shows during a raid boss pull (boss casts, yells, emotes, boss health), for Tools/boss-times to turn into built-in boss times.
local _, RT = ...

local Recorder = {}
RT.Recorder = Recorder

local MAX_PULLS, MAX_LINES = 40, 3000
local HEALTH_EVERY = 2
local CAST_EVENTS = {
    UNIT_SPELLCAST_START = "cast", UNIT_SPELLCAST_CHANNEL_START = "channel", UNIT_SPELLCAST_SUCCEEDED = "done",
}
local CHAT_EVENTS = {
    CHAT_MSG_MONSTER_YELL = "yell", CHAT_MSG_MONSTER_EMOTE = "emote", CHAT_MSG_RAID_BOSS_EMOTE = "emote",
}
local WATCHED = { target = true, focus = true }
for i = 1, 5 do WATCHED["boss" .. i] = true end

local TEXT_ON = "Boss pulls in raids are recorded for the built-in boss times (%d saved). /frt record turns it off."
local TEXT_OFF = "Boss pulls are no longer recorded (%d saved)."

local pull, seen, ticker, lastHealth
local events = CreateFrame("Frame")

-- Casts and chat are only listened to during a recorded pull; they fire constantly in a raid.
local function Watch(on)
    local Set = on and events.RegisterEvent or events.UnregisterEvent
    for event in pairs(CAST_EVENTS) do Set(events, event) end
    for event in pairs(CHAT_EVENTS) do Set(events, event) end
    if C_EncounterTimeline then Set(events, "ENCOUNTER_TIMELINE_EVENT_ADDED") end
end

-- A value the game hides from addons is written as "?".
local function Plain(value)
    if value == nil then return "" end
    if issecretvalue(value) then return "?" end
    return (tostring(value):gsub("[|\r\n]", " "))
end

local function Add(kind, ...)
    if #pull.lines >= MAX_LINES then return end
    local parts = { ("%.1f"):format(GetTime() - pull.started), kind }
    for i = 1, select("#", ...) do parts[#parts + 1] = Plain((select(i, ...))) end
    pull.lines[#pull.lines + 1] = table.concat(parts, "|")
end

local function Health()
    local value = UnitHealthPercent("boss1")
    if value == nil or issecretvalue(value) then
        if lastHealth ~= "?" then Add("hp", "boss1", value) end
        lastHealth = "?"
        return
    end
    local shown = ("%.3f"):format(value)
    if shown ~= lastHealth then Add("hp", "boss1", shown) end
    lastHealth = shown
end

local function Start(encounterID, name)
    local _, kind = IsInInstance()
    if kind ~= "raid" or not RT.DB().recording then return end
    if ticker then ticker:Cancel() end
    pull = { enc = encounterID, name = name, date = time(), started = GetTime(), lines = {} }
    seen, lastHealth = {}, nil
    ticker = C_Timer.NewTicker(HEALTH_EVERY, Health)
    Watch(true)
end

local function Finish(success)
    if not pull then return end
    Watch(false)
    ticker:Cancel()
    pull.success, pull.length = success, math.floor(GetTime() - pull.started)
    pull.started = nil
    local list = RT.DB().recordings
    list[#list + 1] = pull
    while #list > MAX_PULLS do table.remove(list, 1) end
    pull = nil
end

events:SetScript("OnEvent", function(_, event, ...)
    if event == "ENCOUNTER_START" then
        Start(...)
    elseif event == "ENCOUNTER_END" then
        Finish(select(5, ...))
    elseif not pull then
        return
    elseif CAST_EVENTS[event] then
        local unit, castGUID, spellID = ...
        if not WATCHED[unit] then return end
        if castGUID and not issecretvalue(castGUID) then
            local key = event .. castGUID
            if seen[key] then return end
            seen[key] = true
        end
        Add(CAST_EVENTS[event], unit, spellID, (UnitName(unit)))
    elseif CHAT_EVENTS[event] then
        local text, sender = ...
        Add(CHAT_EVENTS[event], sender, text)
    elseif event == "ENCOUNTER_TIMELINE_EVENT_ADDED" then
        local info = ...
        Add("timeline", info.source, info.spellID, info.spellName, info.duration)
    end
end)

function Recorder.Toggle()
    local db = RT.DB()
    db.recording = not db.recording
    RT.Print((db.recording and TEXT_ON or TEXT_OFF):format(#db.recordings))
end

RT.OnReady(function()
    local db = RT.DB()
    db.recordings = db.recordings or {}
    if db.recording == nil then db.recording = true end
    events:RegisterEvent("ENCOUNTER_START")
    events:RegisterEvent("ENCOUNTER_END")
end)
