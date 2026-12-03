-- AuraSounds.lua: sounds the game plays when a chosen aura lands on you, gains a stack or drops off, each optionally filed under a boss.
local _, RT = ...

local AuraSounds = {}
RT.AuraSounds = AuraSounds

local SOUNDS = {
    { "Raid warning", 567397 }, { "Boss warning", 567394 }, { "Alarm 1", 567436 }, { "Alarm 2", 567399 }, { "Alarm 3", 567458 },
    { "Bell", 566564 }, { "Deep bell", 565853 }, { "Ready check", 567409 }, { "Flag taken", 569200 }, { "Level up", 567431 },
}
local EVENTS = { "Applied", "Stack gain", "Removed" }
local TRIGGER = { Applied = "Added", ["Stack gain"] = "ApplicationsIncreased", Removed = "Removed" }
local MAX_THROTTLE = 5
local LINE = "aurasound:%d;on:%s;sound:%s;throttle:%d;"
local BOSS = "boss:%s;"

local NAOWH_MEDIA = "NaowhUI_Media"

-- Naowh Media registers its sounds with LibSharedMedia as it loads, which is before this addon (OptionalDeps).
local shared = LibStub and LibStub("LibSharedMedia-3.0", true)
if shared then
    for _, name in ipairs(shared:List("sound")) do
        local path = shared:Fetch("sound", name)
        if type(path) == "string" and path:find(NAOWH_MEDIA, 1, true) then
            local plain = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub(" %-Naowh$", "")
            SOUNDS[#SOUNDS + 1] = { plain, path }
        end
    end
end

local SOUND_ID, SOUND_NAMES, IS_EVENT = {}, {}, {}
for i = 1, #SOUNDS do
    SOUND_NAMES[i] = SOUNDS[i][1]
    SOUND_ID[SOUNDS[i][1]] = SOUNDS[i][2]
end
for i = 1, #EVENTS do IS_EVENT[EVENTS[i]] = true end

AuraSounds.SOUNDS, AuraSounds.EVENTS, AuraSounds.MAX_THROTTLE = SOUND_NAMES, EVENTS, MAX_THROTTLE

function AuraSounds.SoundID(name)
    return SOUND_ID[name]
end

local events = CreateFrame("Frame")
local registered, rejected = {}, {}
local active, applied = false, nil

local function S()
    return RT.Settings().auraSounds
end

local function Signature(settings)
    return table.concat({ tostring(settings.enabled), tostring(settings.raidOnly), settings.channel }, " ")
end

function AuraSounds.List()
    return RT.DB().auraSounds
end

function AuraSounds.Line(entry)
    local line = LINE:format(entry.spellID, entry.event, entry.sound, entry.throttle)
    return entry.boss and line .. BOSS:format(entry.boss) or line
end

function AuraSounds.Parse(text)
    local entries = {}
    for line in ((text or "") .. "\n"):gmatch("(.-)\r?\n") do
        local spellID, event, sound, throttle = line:match("^%s*aurasound:(%d+);on:([^;]*);sound:([^;]*);throttle:(%d+);")
        spellID, throttle = tonumber(spellID), tonumber(throttle)
        if spellID and spellID > 0 and IS_EVENT[event] and SOUND_ID[sound] and throttle <= MAX_THROTTLE then
            entries[#entries + 1] = { spellID = spellID, event = event, sound = sound, throttle = throttle,
                boss = line:match(";boss:([^;]+);") }
        end
    end
    return entries
end

function AuraSounds.Put(list, entry)
    for i = 1, #list do
        if list[i].spellID == entry.spellID and list[i].event == entry.event then
            list[i] = entry
            return
        end
    end
    list[#list + 1] = entry
end

function AuraSounds.Status(entry)
    if not active then return "off" end
    return rejected[entry] and "rejected" or "on"
end

function AuraSounds.Play(sound)
    PlaySoundFile(SOUND_ID[sound], S().channel)
end

function AuraSounds.Apply()
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        RT.Fire("AuraSoundsChanged")
        return
    end
    events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    for i = 1, #registered do C_UnitAuras.RemoveAuraSound(registered[i]) end
    wipe(registered)
    wipe(rejected)
    local settings = S()
    applied = Signature(settings)
    active = settings.enabled and (not settings.raidOnly or RT.InRaidInstance())
    if active then
        local list = AuraSounds.List()
        for i = 1, #list do
            local entry = list[i]
            local id = C_UnitAuras.AddAuraSound(Enum.UnitAuraSoundTrigger[TRIGGER[entry.event]], {
                unitToken = "player",
                spellID = entry.spellID,
                soundFileID = tonumber(SOUND_ID[entry.sound]),
                soundFileName = type(SOUND_ID[entry.sound]) == "string" and SOUND_ID[entry.sound] or nil,
                outputChannel = settings.channel,
                throttleSeconds = entry.throttle,
            })
            if id then registered[#registered + 1] = id else rejected[entry] = true end
        end
    end
    RT.Fire("AuraSoundsChanged")
end

function AuraSounds.Add(spellID, event, sound, throttle, boss)
    AuraSounds.Put(AuraSounds.List(), { spellID = spellID, event = event, sound = sound, throttle = throttle, boss = boss })
    AuraSounds.Apply()
end

function AuraSounds.Remove(entry)
    local list = AuraSounds.List()
    for i = 1, #list do
        if list[i] == entry then
            table.remove(list, i)
            break
        end
    end
    AuraSounds.Apply()
end

function AuraSounds.Export()
    local lines, list = {}, AuraSounds.List()
    for i = 1, #list do lines[i] = AuraSounds.Line(list[i]) end
    return table.concat(lines, "\n")
end

function AuraSounds.Import(text)
    local entries, list = AuraSounds.Parse(text), AuraSounds.List()
    for i = 1, #entries do AuraSounds.Put(list, entries[i]) end
    AuraSounds.Apply()
    return #entries
end

events:SetScript("OnEvent", AuraSounds.Apply)
RT.Listen("SettingsChanged", function()
    if Signature(S()) ~= applied then AuraSounds.Apply() end
end)
RT.Listen("ProfileChanged", AuraSounds.Apply)
RT.OnReady(function()
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
end)
