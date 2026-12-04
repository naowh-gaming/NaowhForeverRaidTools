-- Interrupts.lua: follows the kick rotation written in the reminders by counting casts on one enemy, and shows whose kick it is.
local _, RT = ...

local Interrupts = {}
RT.Interrupts = Interrupts

local Notes, Store, Display = RT.Notes, RT.Store, RT.Display

local UNITS = { Target = "target", Focus = "focus", ["Boss 1"] = "boss1" }
local SWAP_EVENT = { target = "PLAYER_TARGET_CHANGED", focus = "PLAYER_FOCUS_CHANGED" }
local STEP_SECONDS = 4
local SAMPLE = { slot = 1, name = "Quillon", next = true }
local STUDIO = { 0.031, 0.035, 0.047 }
local INK = { 0.961, 0.965, 0.973 }

local TEXT_KICK = "Kick"
local TEXT_NOW = "KICK"
local TEXT_NEXT = "then you"
local PROBE_SECONDS = 60
local PROBE_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP" }
local TEXT_PROBE_ON = "Watching your target's casts for one minute. Target an enemy that casts."
local TEXT_PROBE_OFF = "Stopped watching casts."
local TEXT_PROBE_EVENT = "Cast event: %s"
local TEXT_NO_ROTATION = "You are not in any rotation in the loaded reminders."

local box
local group, myIndex
local count, casting = 0, false
local watching = false
local hideTimer

function Interrupts.Find(groups, name)
    for g = 1, #groups do
        for i = 1, #groups[g] do
            if groups[g][i]:lower() == name then return groups[g], i end
        end
    end
end

function Interrupts.State(rotation, mine, casts)
    local slot = casts % #rotation + 1
    return {
        slot = slot,
        name = rotation[slot],
        mine = slot == mine,
        next = slot % #rotation + 1 == mine and #rotation > 1,
    }
end

function Interrupts.Rotation()
    local names = { UnitName("player"):lower(), RT.Nicknames.Tag() }
    for _, text in ipairs({ Store.PersonalText() or "", Store.SharedText() or "" }) do
        local groups = Notes.Parse(text).interrupts
        for n = 1, #names do
            local found, index = Interrupts.Find(groups, names[n])
            if found then return found, index end
        end
    end
end

local function Build()
    if box then return end
    local anchor = Display.Anchor("Interrupt")
    box = CreateFrame("Frame", nil, anchor)
    box:SetPoint("TOP")
    box.bg = box:CreateTexture(nil, "BACKGROUND")
    box.bg:SetAllPoints()
    box.border = Display.Border(box)
    box.number = box:CreateFontString(nil, "OVERLAY")
    box.number:SetPoint("CENTER")
    box.name = box:CreateFontString(nil, "OVERLAY")
    box.name:SetJustifyH("LEFT")
    box:Hide()
end

local function Paint(state)
    Build()
    local S = RT.Settings().interrupt
    local colour = state.mine and S.now or state.next and S.next or S.idle
    local ink = (state.mine or state.next) and STUDIO or INK
    box:SetSize(S.width, S.height)
    box.border:SetStyle(S.borderStyle)
    box.border:SetShown(S.border)
    box.bg:SetTexture(RT.Media.Texture(S.texture))
    box.bg:SetVertexColor(colour.r, colour.g, colour.b)
    local font = RT.Media.Font(S.font)
    box.number:SetFont(font, S.numberSize, RT.Media.Flags("", S.slug))
    box.number:SetTextColor(ink[1], ink[2], ink[3])
    box.number:SetText(state.slot)
    box.name:SetFont(font, S.nameSize, RT.Media.Flags("OUTLINE", S.slug))
    box.name:ClearAllPoints()
    box.name:SetPoint("LEFT", box, "RIGHT", S.spacing, 0)
    box.name:SetShown(S.showName)
    box.name:SetText(state.mine and TEXT_NOW or state.next and state.name .. "\n" .. TEXT_NEXT or state.name)
    box:Show()
end

local function Update()
    if group then Paint(Interrupts.State(group, myIndex, count)) end
end

local function Hide()
    if box and not Display.IsUnlocked("Interrupt") then box:Hide() end
end

local events = CreateFrame("Frame")

local function Unwatch()
    if not watching then return end
    watching = false
    events:UnregisterEvent("UNIT_SPELLCAST_START")
    events:UnregisterEvent("UNIT_SPELLCAST_STOP")
    events:UnregisterEvent("UNIT_SPELLCAST_CHANNEL_START")
    events:UnregisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
    events:UnregisterEvent("PLAYER_TARGET_CHANGED")
    events:UnregisterEvent("PLAYER_FOCUS_CHANGED")
    group = nil
    Hide()
end

local function Watch()
    Unwatch()
    local S = RT.Settings().interrupt
    if not S.enabled then return end
    group, myIndex = Interrupts.Rotation()
    if not group then return end
    local unit = UNITS[S.unit] or "target"
    watching, count, casting = true, 0, false
    events:RegisterUnitEvent("UNIT_SPELLCAST_START", unit)
    events:RegisterUnitEvent("UNIT_SPELLCAST_STOP", unit)
    events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", unit)
    events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", unit)
    if SWAP_EVENT[unit] then events:RegisterEvent(SWAP_EVENT[unit]) end
    Update()
end

events:SetScript("OnEvent", function(_, event)
    if event == "ENCOUNTER_START" then
        if RT.InRaidInstance() then Watch() end
    elseif event == "ENCOUNTER_END" then
        Unwatch()
    elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
        casting = false
    elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
        if casting then return end
        casting = true
        Update()
        if count % #group + 1 == myIndex and RT.Settings().interrupt.speak then Display.Speak(TEXT_KICK) end
    elseif casting then
        casting = false
        count = count + 1
        Update()
    end
end)

function Interrupts.Step()
    if watching then return end
    local rotation, mine = Interrupts.Rotation()
    if not rotation then
        RT.Print(TEXT_NO_ROTATION)
        return
    end
    Paint(Interrupts.State(rotation, mine, count))
    count = count + 1
    if hideTimer then hideTimer:Cancel() end
    hideTimer = C_Timer.NewTimer(STEP_SECONDS, Hide)
end

local probe = CreateFrame("Frame")
probe:SetScript("OnEvent", function(_, event) RT.Print(TEXT_PROBE_EVENT:format(event)) end)

function Interrupts.Probe()
    for i = 1, #PROBE_EVENTS do probe:RegisterUnitEvent(PROBE_EVENTS[i], "target") end
    RT.Print(TEXT_PROBE_ON)
    C_Timer.After(PROBE_SECONDS, function()
        probe:UnregisterAllEvents()
        RT.Print(TEXT_PROBE_OFF)
    end)
end

RT.Listen("Unlocked", function()
    if Display.IsUnlocked("Interrupt") then
        Paint(SAMPLE)
    elseif watching then
        Update()
    elseif box then
        box:Hide()
    end
end)
RT.Listen("SettingsChanged", function()
    if box and box:IsShown() then
        if Display.IsUnlocked("Interrupt") then Paint(SAMPLE) else Update() end
    end
end)

RT.OnReady(function()
    events:RegisterEvent("ENCOUNTER_START")
    events:RegisterEvent("ENCOUNTER_END")
end)
