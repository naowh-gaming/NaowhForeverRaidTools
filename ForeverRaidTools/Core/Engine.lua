-- Engine.lua: schedules the loaded reminders from the pull countdown and the encounter start (later phases at the start times in the note's boss timings), and cancels them when the fight ends.
local _, RT = ...

local Engine = {}
RT.Engine = Engine

local Notes, Store, Display = RT.Notes, RT.Store, RT.Display

local RANGED_CLASS = { HUNTER = true, MAGE = true, WARLOCK = true, PRIEST = true }
local RANGED_SPEC = { DRUID = 1, SHAMAN = 1 }

local TEXT_TEST_ON = "Testing the loaded reminders. Type /frt test again to stop."
local TEXT_TEST_OFF = "Test stopped."
local TEXT_TEST_EMPTY = "Nothing to test: load a note first."
local TEST_TAIL = 1
local BAR_LEAD = 30
local DEMO_FIRST, DEMO_STAGGER, DEMO_EVERY, DEMO_LENGTH = 8, 6, 45, 180
local UNKNOWN_ICON = 134400

local timers = {}
local running, testing, pulling = false, false, false
local myGroup, sharedFirst

local function FullName()
    return RT.BareName(GetUnitName("player", true))
end

local function FindMyGroup()
    myGroup, sharedFirst = nil, false
    if not IsInRaid() then return end
    local full = FullName()
    local first = full:match("^%S+")
    local roster = RT.Roster()
    for i = 1, #roster do
        if roster[i].name == full then
            myGroup = "group" .. roster[i].subgroup
        elseif roster[i].first == first then
            sharedFirst = true
        end
    end
end

local function Me()
    local _, classFile, classID = UnitClass("player")
    local role = UnitGroupRolesAssigned("player")
    local spec = C_SpecializationInfo.GetSpecialization()
    local specID = spec and C_SpecializationInfo.GetSpecializationInfo(spec)
    local range = "melee"
    if role == "HEALER" or RANGED_CLASS[classFile] or (role ~= "TANK" and RANGED_SPEC[classFile] == spec) then
        range = "ranged"
    end
    return {
        name = UnitName("player"):lower(),
        fullName = FullName(),
        sharedFirst = sharedFirst,
        nickname = RT.Nicknames.Tag(),
        role = role and role ~= "NONE" and role:lower() or nil,
        range = range,
        group = myGroup,
        specID = specID and tostring(specID) or nil,
        classID = tostring(classID),
        class = classFile,
    }
end

Engine.Me = Me

local function Collect(encounterID)
    local S = RT.Settings()
    local me = Me()
    local out, seen = {}, {}
    local function Add(text)
        if not text then return end
        local reminders = Notes.Parse(text).reminders
        for i = 1, #reminders do
            local r = reminders[i]
            if (not encounterID or r.encounterID == encounterID)
                and (S.showAll or Notes.Matches(r.tag, me, S.ignoreEveryone)) then
                local key = Notes.Key(r)
                if not seen[key] then
                    seen[key] = true
                    out[#out + 1] = r
                end
            end
        end
    end
    if S.usePersonal then Add(Store.PersonalText()) end
    if S.useShared then Add(Store.SharedText()) end
    if encounterID then
        local alerts = RT.Alerts.For(encounterID, me)
        for i = 1, #alerts do out[#out + 1] = alerts[i] end
    end
    return out
end

Engine.Collect = Collect

local function Lead(reminder)
    local S = RT.Settings()
    return reminder.dur or (reminder.spellID and S.spellDuration or S.textDuration)
end

local function After(delay, reminder, duration)
    if duration <= 0 then return end
    if delay <= 0 then
        Display.Show(reminder, duration)
        return
    end
    timers[#timers + 1] = C_Timer.NewTimer(delay, function() Display.Show(reminder, duration) end)
end

local function Schedule(reminders, starts, from)
    local count, last = 0, 0
    for i = 1, #reminders do
        local r = reminders[i]
        local start = starts[r.phase]
        if start and r.time >= 0 then
            local fires = start + r.time - from
            if fires >= 0 then
                local lead = math.min(Lead(r), fires)
                After(fires - lead, r, lead)
                count, last = count + 1, math.max(last, fires)
            end
        end
    end
    return count, last
end

local function NoteTimings(encounterID, has)
    local S = RT.Settings()
    for _, text in ipairs({ S.useShared and Store.SharedText() or "", S.usePersonal and Store.PersonalText() or "" }) do
        local timings = Notes.Parse(text).timings[encounterID]
        if timings and has(timings) then return timings end
    end
end

local function Starts(encounterID)
    return Notes.PhaseStarts(NoteTimings(encounterID, function(t) return next(t.phases) ~= nil end))
end

function Engine.Stop()
    for i = 1, #timers do timers[i]:Cancel() end
    wipe(timers)
    local wasTesting = testing
    if pulling then C_EncounterTimeline.CancelAllScriptEvents() end
    running, testing, pulling = false, false, false
    if not Display.IsUnlocked() then Display.Clear() end
    if wasTesting then RT.Fire("TestEnded") end
end


function Engine.IsTesting()
    return testing
end

function Engine.Test()
    if testing then
        Engine.Stop()
        RT.Print(TEXT_TEST_OFF)
        return
    end
    Engine.Stop()
    local count, last = Schedule(Collect(), Notes.PhaseStarts(), 0)
    if count == 0 then
        RT.Print(TEXT_TEST_EMPTY)
        return
    end
    timers[#timers + 1] = C_Timer.NewTimer(last + TEST_TAIL, function()
        testing = false
        RT.Fire("TestEnded")
    end)
    testing = true
    RT.Print(TEXT_TEST_ON)
end

function Engine.Simulate(reminders, starts, from)
    Engine.Stop()
    local count, last = Schedule(reminders, starts, from)
    if count == 0 then return false end
    timers[#timers + 1] = C_Timer.NewTimer(last + TEST_TAIL, function()
        testing = false
        RT.Fire("TestEnded")
    end)
    testing = true
    return true
end

local function TestCasts(boss, starts)
    local casts = {}
    local timings = NoteTimings(boss.encounter, function(t) return #t.casts > 0 end)
    for _, cast in ipairs(timings and timings.casts or Notes.BuiltIn(boss.encounter) or {}) do
        local spellID, start = tonumber(cast.row), starts[cast.phase]
        if spellID and start and start + cast.time > 0 then casts[#casts + 1] = { spellID = spellID, at = start + cast.time } end
    end
    if #casts > 0 then return casts end
    for i, spellID in ipairs(boss.abilities) do
        for at = DEMO_FIRST + (i - 1) * DEMO_STAGGER, DEMO_LENGTH, DEMO_EVERY do
            casts[#casts + 1] = { spellID = spellID, at = at }
        end
    end
    return casts
end

local function AddBar(spellID, duration)
    C_EncounterTimeline.AddScriptEvent({ spellID = spellID, duration = duration,
        iconFileID = C_Spell.GetSpellTexture(spellID) or UNKNOWN_ICON })
end

function Engine.TestPull(boss)
    Engine.Stop()
    local starts = Starts(boss.encounter)
    local count, last = Schedule(Collect(boss.encounter), starts, 0)
    local casts = TestCasts(boss, starts)
    for _, cast in ipairs(casts) do
        local shows = math.max(0, cast.at - BAR_LEAD)
        if shows == 0 then
            AddBar(cast.spellID, cast.at)
        else
            timers[#timers + 1] = C_Timer.NewTimer(shows, function() AddBar(cast.spellID, BAR_LEAD) end)
        end
        last = math.max(last, cast.at)
    end
    if count == 0 and #casts == 0 then return false end
    timers[#timers + 1] = C_Timer.NewTimer(last + TEST_TAIL, Engine.Stop)
    testing, pulling = true, true
    RT.Fire("TestPullStarted")
    return true
end

function Engine.IsTestPull()
    return pulling
end

local function OnCountdown(timeRemaining)
    if not RT.InRaidInstance() then return end
    Engine.Stop()
    local reminders = Collect(Engine.pullBoss)
    for i = 1, #reminders do
        local r = reminders[i]
        if r.time < 0 then
            local fires = timeRemaining + r.time
            if fires >= 0 then
                local lead = math.min(Lead(r), fires)
                After(fires - lead, r, lead)
            end
        end
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, a, b, _, _, killed)
    if event == "ENCOUNTER_START" then
        if not RT.InRaidInstance() then return end
        Display.Lock()
        Engine.Stop()
        running = true
        local spec = C_SpecializationInfo.GetSpecialization()
        local auto = Store.AutoLoadFor(a, spec and C_SpecializationInfo.GetSpecializationInfo(spec))
        if auto and auto ~= Store.LoadedID("personal") then Store.Load("personal", auto) end
        Schedule(Collect(a), Starts(a), 0)
    elseif event == "ENCOUNTER_END" then
        Engine.Stop()
        if killed == 1 and a == Engine.pullBoss then Engine.pullBoss = nil end
    elseif event == "START_PLAYER_COUNTDOWN" then
        OnCountdown(b)
    elseif event == "CANCEL_PLAYER_COUNTDOWN" then
        if not running then Engine.Stop() end
    elseif event == "GROUP_ROSTER_UPDATE" then
        FindMyGroup()
    end
end)

RT.OnReady(function()
    events:RegisterEvent("ENCOUNTER_START")
    events:RegisterEvent("ENCOUNTER_END")
    events:RegisterEvent("START_PLAYER_COUNTDOWN")
    events:RegisterEvent("CANCEL_PLAYER_COUNTDOWN")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    FindMyGroup()
end)
