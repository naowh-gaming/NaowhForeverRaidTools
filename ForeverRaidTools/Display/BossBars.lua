-- BossBars.lua: the game's boss timeline drawn as bars in raids; a bar close to firing moves to the emphasized display. The game's own timeline is hidden through its overrideViewType attribute, which Blizzard reads so an addon can replace it.
local _, RT = ...

local BossBars = {}
RT.BossBars = BossBars

local Display, Media = RT.Display, RT.Media

local TICK = 0.1
local DECIMALS_UNDER = 3
local TEXT_INSET = 6
local ICON_CROP = 0.08
local HANDLE_HEIGHT = 22
local PAUSED_ALPHA = 0.5
local BACK = { 0.031, 0.035, 0.047, 0.8 }
local STORE = { BossBar = "bossBar", BossEmph = "bossEmph" }
local SAMPLES = {
    { kind = "BossBar", name = "Flame Wave", left = 24, fill = 0.55, icon = "Interface\\Icons\\Spell_Fire_FlameBolt" },
    { kind = "BossBar", name = "Shadow Bolt Volley", left = 37, fill = 0.75, icon = "Interface\\Icons\\Spell_Shadow_ShadowBolt" },
    { kind = "BossBar", name = "Cleave", left = 52, fill = 0.9, icon = "Interface\\Icons\\Ability_Warrior_Cleave" },
    { kind = "BossEmph", name = "Living Bomb", left = 6, fill = 0.2, icon = "Interface\\Icons\\Spell_Fire_SelfDestruct" },
}

local events = CreateFrame("Frame")
local shown, pool, samples, seen = {}, {}, {}, {}
local lists = { BossBar = {}, BossEmph = {} }
local sinceTick = 0
local inRaid = false

local function TimeText(left)
    if left <= 0 then return "" end
    if left < DECIMALS_UNDER then return ("%.1f"):format(left) end
    if left < 60 then return tostring(math.ceil(left)) end
    return ("%d:%02d"):format(math.floor(left / 60), math.floor(left % 60))
end

BossBars.TimeText = TimeText

local function NewBar()
    local f = CreateFrame("Frame")
    f.border = Display.Border(f)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT")
    f.icon:SetPoint("BOTTOMLEFT")
    f.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    f.bar = CreateFrame("StatusBar", nil, f)
    f.back = f.bar:CreateTexture(nil, "BACKGROUND")
    f.back:SetAllPoints()
    f.back:SetColorTexture(BACK[1], BACK[2], BACK[3], BACK[4])
    f.time = f.bar:CreateFontString(nil, "OVERLAY")
    f.time:SetPoint("RIGHT", -TEXT_INSET, 0)
    f.name = f.bar:CreateFontString(nil, "OVERLAY")
    f.name:SetPoint("LEFT", TEXT_INSET, 0)
    f.name:SetPoint("RIGHT", f.time, "LEFT", -TEXT_INSET, 0)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    return f
end

local function Style(f, kind)
    local style = RT.Settings()[STORE[kind]]
    local font, ink, fill = Media.Font(style.font), style.ink, style.fill
    f:SetParent(Display.Anchor(kind))
    f:SetSize(style.width, style.height)
    f.border:SetStyle(style.borderStyle)
    f.border:SetShown(style.border)
    f.icon:SetShown(style.icon)
    f.icon:SetWidth(style.height)
    f.bar:ClearAllPoints()
    f.bar:SetPoint("TOPLEFT", style.icon and style.height or 0, 0)
    f.bar:SetPoint("BOTTOMRIGHT")
    f.bar:SetStatusBarTexture(Media.Texture(style.texture))
    f.bar:SetStatusBarColor(fill.r, fill.g, fill.b)
    f.name:SetFont(font, style.size, "OUTLINE")
    f.time:SetFont(font, style.size, "OUTLINE")
    f.name:SetTextColor(ink.r, ink.g, ink.b)
    f.time:SetTextColor(ink.r, ink.g, ink.b)
    f.kind = kind
end

local function Place(kind)
    local list, style, anchor = lists[kind], RT.Settings()[STORE[kind]], Display.Anchor(kind)
    for i = 1, #list do
        local f, step = list[i], (i - 1) * (style.height + style.spacing)
        f:ClearAllPoints()
        if style.grow == "Up" then
            f:SetPoint("BOTTOM", anchor, "TOP", 0, HANDLE_HEIGHT + step)
        else
            f:SetPoint("TOP", anchor, "TOP", 0, -step)
        end
        f:Show()
    end
end

local function Release(id)
    local f = shown[id]
    shown[id] = nil
    f:Hide()
    f.bar:SetMinMaxValues(0, 0)
    pool[#pool + 1] = f
end

function BossBars.Update()
    local emph = RT.Settings().bossEmph
    local ids = C_EncounterTimeline.GetSortedEventList()
    wipe(lists.BossBar)
    wipe(lists.BossEmph)
    wipe(seen)
    for i = 1, #ids do
        local id = ids[i]
        local left = C_EncounterTimeline.GetEventTimeRemaining(id)
        local kind = emph.enabled and left <= emph.at and "BossEmph" or "BossBar"
        local f = shown[id]
        if not f then
            f = table.remove(pool) or NewBar()
            Style(f, kind)
            local info = C_EncounterTimeline.GetEventInfo(id)
            f.name:SetText(info.spellName)
            f.icon:SetTexture(info.iconFileID)
            f.bar:SetTimerDuration(C_EncounterTimeline.GetEventTimer(id), Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.RemainingTime)
            shown[id] = f
        elseif f.kind ~= kind then
            Style(f, kind)
        end
        f.time:SetText(TimeText(left))
        f:SetAlpha(C_EncounterTimeline.GetEventState(id) == Enum.EncounterTimelineEventState.Paused and PAUSED_ALPHA or 1)
        seen[id] = true
        lists[kind][#lists[kind] + 1] = f
    end
    for id in pairs(shown) do
        if not seen[id] then Release(id) end
    end
    Place("BossBar")
    Place("BossEmph")
    return #ids > 0
end

local function HideSamples()
    for i = 1, #samples do samples[i]:Hide() end
end

local function ShowSamples()
    wipe(lists.BossBar)
    wipe(lists.BossEmph)
    for i = 1, #SAMPLES do
        local sample = SAMPLES[i]
        local f = samples[i] or NewBar()
        samples[i] = f
        Style(f, sample.kind)
        f.name:SetText(sample.name)
        f.icon:SetTexture(sample.icon)
        f.bar:SetMinMaxValues(0, 1)
        f.bar:SetValue(sample.fill)
        f.time:SetText(TimeText(sample.left))
        f:SetAlpha(1)
        lists[sample.kind][#lists[sample.kind] + 1] = f
    end
    Place("BossBar")
    Place("BossEmph")
end

local function OnUpdate(_, elapsed)
    sinceTick = sinceTick + elapsed
    if sinceTick < TICK then return end
    sinceTick = 0
    if BossBars.Update() then return end
    events:SetScript("OnUpdate", nil)
    if Display.IsUnlocked() then ShowSamples() end
end

local function Active()
    return RT.Settings().bossBar.enabled and inRaid
end

local function Start()
    HideSamples()
    sinceTick = TICK
    events:SetScript("OnUpdate", OnUpdate)
end

local function Stop()
    events:SetScript("OnUpdate", nil)
    for id in pairs(shown) do Release(id) end
end

local function UpdateBlizzard()
    -- Blizzard_EncounterTimeline loads only for the standard game type, so some Forever clients have no timeline frame.
    if not EncounterTimeline then return end
    local S = RT.Settings().bossBar
    local want = S.enabled and S.hideBlizzard and inRaid and Enum.EncounterTimelineViewType.None or nil
    if EncounterTimeline:GetAttribute("overrideViewType") == want then return end
    EncounterTimeline:SetAttribute("overrideViewType", want)
    if want then
        C_EncounterTimeline.SetViewType(want)
    else
        EncounterTimeline:UpdateSystemSettingViewType()
    end
end

local function Apply()
    UpdateBlizzard()
    for _, f in pairs(shown) do f.kind = nil end
    if not Active() then
        Stop()
    elseif C_EncounterTimeline.HasAnyEvents() then
        Start()
    end
    if Display.IsUnlocked() and not next(shown) then ShowSamples() end
end

events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
        inRaid = RT.InRaidInstance()
        Apply()
    elseif Active() then
        Start()
    end
end)

RT.Listen("SettingsChanged", Apply)
RT.Listen("ProfileChanged", Apply)
RT.Listen("Unlocked", function(unlocked)
    if unlocked and not next(shown) then ShowSamples() else HideSamples() end
end)
RT.OnReady(function()
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
    inRaid = RT.InRaidInstance()
    Apply()
end)
