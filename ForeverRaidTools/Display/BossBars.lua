-- BossBars.lua: the game's boss timeline drawn as bars; a bar close to firing moves to the emphasized display. The game's own timeline is hidden through its overrideViewType attribute, which Blizzard reads so an addon can replace it.
local _, RT = ...

local BossBars = {}
RT.BossBars = BossBars

local Display, Media = RT.Display, RT.Media

local TICK = 0.1
local TEXT_INSET = 6
local HANDLE_HEIGHT = 22
local PAUSED_ALPHA = 0.5
local BACK_ALPHA = 0.8
local MARK_INSET, MARK_GAP = 3, 2
local ROLE_ICONS, OTHER_ICONS = 128 + 256 + 512, 1 + 2 + 4 + 8 + 16 + 32 + 64
local OUTLINES = { None = "", Thin = "OUTLINE", Thick = "THICKOUTLINE" }
local STORE = { BossBar = "bossBar", BossEmph = "bossEmph" }
local SAMPLES = {
    { kind = "BossBar", name = "Flame Wave", left = 24, fill = 0.55, icon = "Interface\\Icons\\Spell_Fire_FlameBolt" },
    { kind = "BossBar", name = "Shadow Bolt Volley", left = 37, fill = 0.75, icon = "Interface\\Icons\\Spell_Shadow_ShadowBolt" },
    { kind = "BossBar", name = "Cleave", left = 52, fill = 0.9, icon = "Interface\\Icons\\Ability_Warrior_Cleave" },
    { kind = "BossEmph", name = "Living Bomb", left = 6, fill = 0.2, icon = "Interface\\Icons\\Spell_Fire_SelfDestruct" },
}

local events = CreateFrame("Frame")
local shown, pool, samples, seen = {}, {}, {}, {}
-- Per timeline event, so a restyle that rebuilds the bars does not replay their cues.
local counted, sounded = {}, {}
local lists = { BossBar = {}, BossEmph = {} }
local sinceTick = 0
local inRaid, testPull, testing = false, false, false
local testTicker

local function Look()
    return RT.Settings().bossBar
end

local function TimeText(left, under)
    if left <= 0 then return "" end
    if left < (under or Look().decimals) then return ("%.1f"):format(left) end
    if left < 60 then return tostring(math.ceil(left)) end
    return ("%d:%02d"):format(math.floor(left / 60), math.floor(left % 60))
end

BossBars.TimeText = TimeText

function BossBars.Abilities()
    return RT.DB().bossAbilities
end

local function Ability(spellID)
    if spellID == nil or issecretvalue(spellID) then return nil end
    return BossBars.Abilities()[spellID]
end

local function NewBar()
    local f = CreateFrame("Frame")
    f.border = Display.Border(f)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.bar = CreateFrame("StatusBar", nil, f)
    f.back = f.bar:CreateTexture(nil, "BACKGROUND")
    f.back:SetAllPoints()
    f.time = f.bar:CreateFontString(nil, "OVERLAY")
    f.time:SetPoint("LEFT", TEXT_INSET, 0)
    f.time:SetPoint("RIGHT", -TEXT_INSET, 0)
    f.time:SetWordWrap(false)
    f.name = f.bar:CreateFontString(nil, "OVERLAY")
    f.name:SetPoint("LEFT", TEXT_INSET, 0)
    f.name:SetWordWrap(false)
    f.marks = {}
    for i = 1, 4 do
        f.marks[i] = f.bar:CreateTexture(nil, "OVERLAY")
        f.marks[i]:SetAlpha(0)
    end
    return f
end

local function Style(f, kind, anchorKind)
    local style, look = RT.Settings()[STORE[kind]], Look()
    local font, ink, fill, back = Media.Font(style.font), style.ink, f.colour or style.fill, look.back
    local flags = OUTLINES[look.outline]
    if look.mono then flags = flags == "" and "MONOCHROME" or flags .. ", MONOCHROME" end
    flags = Media.Flags(flags, style.slug)
    local h, gap, crop = style.height, look.iconGap, look.zoom / 100
    f:SetParent(Display.Anchor(anchorKind))
    f:SetSize(style.width, h)
    f.border:SetStyle(style.borderStyle)
    f.border:SetShown(style.border)
    f.icon:SetShown(style.icon)
    f.icon:SetSize(h, h)
    f.icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
    f.icon:ClearAllPoints()
    f.bar:ClearAllPoints()
    local room = style.icon and h + gap or 0
    if look.iconSide == "Right" then
        f.icon:SetPoint("TOPRIGHT")
        f.bar:SetPoint("TOPLEFT")
        f.bar:SetPoint("BOTTOMRIGHT", -room, 0)
    else
        f.icon:SetPoint("TOPLEFT")
        f.bar:SetPoint("TOPLEFT", room, 0)
        f.bar:SetPoint("BOTTOMRIGHT")
    end
    f.bar:SetStatusBarTexture(Media.Texture(style.texture))
    f.bar:SetStatusBarColor(fill.r, fill.g, fill.b)
    f.back:SetColorTexture(back.r, back.g, back.b, BACK_ALPHA)
    f.name:SetFont(font, style.size, flags)
    f.time:SetFont(font, style.size, flags)
    f.name:SetTextColor(ink.r, ink.g, ink.b)
    f.time:SetTextColor(ink.r, ink.g, ink.b)
    f.name:SetShown(look.showName)
    f.time:SetShown(look.showTime)
    f.name:SetJustifyH(look.nameAlign:upper())
    f.time:SetJustifyH(look.timeAlign:upper())
    local mark = h - MARK_INSET * 2
    for i = 1, 4 do
        f.marks[i]:SetSize(mark, mark)
        f.marks[i]:ClearAllPoints()
        f.marks[i]:SetPoint("RIGHT", f.bar, "RIGHT", -(TEXT_INSET + style.size * 2 + (i - 1) * (mark + MARK_GAP)), 0)
    end
    f.name:SetPoint("RIGHT", f.marks[4], "LEFT", -MARK_GAP, 0)
    f.kind = kind
end

local function Place(kind)
    local list, style, anchor = lists[kind], RT.Settings()[STORE[kind]], Display.Anchor(kind)
    local limit = kind == "BossBar" and Look().limit or #list
    local y = 0
    for i = 1, #list do
        local f = list[i]
        f:ClearAllPoints()
        if i > limit then
            f:Hide()
        else
            if style.grow == "Up" then
                f:SetPoint("BOTTOM", anchor, "TOP", 0, HANDLE_HEIGHT + y)
            else
                f:SetPoint("TOP", anchor, "TOP", 0, -y)
            end
            y = y + f:GetHeight() + style.spacing
            f:Show()
        end
    end
end

local function Release(id)
    local f = shown[id]
    shown[id] = nil
    f:Hide()
    f.bar:SetMinMaxValues(0, 0)
    f.ability, f.colour, f.place = nil, nil, nil
    for i = 1, 4 do f.marks[i]:SetAlpha(0) end
    pool[#pool + 1] = f
end

local function Indicators(f, id)
    local look = Look()
    local roles = look.roleIcons and ROLE_ICONS or 0
    local other = look.dangerIcons and OTHER_ICONS or 0
    C_EncounterTimeline.SetEventIconTextures(id, roles, { f.marks[1], f.marks[2] })
    C_EncounterTimeline.SetEventIconTextures(id, other, { f.marks[3], f.marks[4] })
end

local function Cue(f, id, left, emphAt)
    local ability = f.ability
    if not ability then return end
    if ability.countdown and left > 0 and left <= ability.countdown then
        local n = math.ceil(left)
        if n ~= counted[id] then
            counted[id] = n
            Display.Count(n)
        end
    end
    if ability.sound and not sounded[id] and left <= emphAt then
        sounded[id] = true
        Display.PlaySound(ability.sound)
    end
end

function BossBars.Update()
    local emph, look = RT.Settings().bossEmph, Look()
    -- Forever puts events on the Indeterminate track, which the default filter treats as hidden.
    local ids = C_EncounterTimeline.GetSortedEventList(nil, nil, true, false)
    wipe(lists.BossBar)
    wipe(lists.BossEmph)
    wipe(seen)
    for i = 1, #ids do
        local id = ids[i]
        local left = C_EncounterTimeline.GetEventTimeRemaining(id)
        local f = shown[id]
        local info
        if not f then
            info = C_EncounterTimeline.GetEventInfo(id)
        end
        local ability = f and f.ability or (info and Ability(info.spellID))
        if not (ability and ability.off) then
            local emphasized = emph.enabled and not (ability and ability.noEmph) and left <= emph.at
            local kind = emphasized and "BossEmph" or "BossBar"
            local place = emphasized and emph.move and "BossEmph" or "BossBar"
            if not f then
                f = table.remove(pool) or NewBar()
                f.ability = ability
                f.colour = ability and ability.colour
                Style(f, kind, place)
                f.name:SetText(info.spellName)
                f.icon:SetTexture(info.iconFileID)
                f.bar:SetTimerDuration(C_EncounterTimeline.GetEventTimer(id), Enum.StatusBarInterpolation.Immediate,
                    look.fillUp and Enum.StatusBarTimerDirection.ElapsedTime or Enum.StatusBarTimerDirection.RemainingTime)
                Indicators(f, id)
                shown[id] = f
            elseif f.kind ~= kind or f.place ~= place then
                Style(f, kind, place)
            end
            f.place = place
            f.time:SetText(TimeText(left))
            f:SetAlpha(C_EncounterTimeline.GetEventState(id) == Enum.EncounterTimelineEventState.Paused and PAUSED_ALPHA or 1)
            Cue(f, id, left, emph.at)
            seen[id] = true
            lists[place][#lists[place] + 1] = f
        end
    end
    for id in pairs(shown) do
        if not seen[id] then Release(id) end
    end
    for id in pairs(counted) do
        if not seen[id] then counted[id] = nil end
    end
    for id in pairs(sounded) do
        if not seen[id] then sounded[id] = nil end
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
        Style(f, sample.kind, sample.kind)
        f.name:SetText(sample.name)
        f.icon:SetTexture(sample.icon)
        f.bar:SetMinMaxValues(0, 1)
        f.bar:SetValue(Look().fillUp and 1 - sample.fill or sample.fill)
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
    if Display.IsUnlocked("BossBar") then ShowSamples() end
end

local function Active()
    return Look().enabled and (inRaid or testPull or testing)
end

local function Start()
    HideSamples()
    sinceTick = TICK
    events:SetScript("OnUpdate", OnUpdate)
end

local function Stop()
    events:SetScript("OnUpdate", nil)
    for id in pairs(shown) do Release(id) end
    wipe(counted)
    wipe(sounded)
end

local function UpdateBlizzard()
    -- Blizzard_EncounterTimeline loads only for the standard game type, so some Forever clients have no timeline frame.
    if not EncounterTimeline then return end
    local S = Look()
    local want = S.enabled and S.hideBlizzard and (inRaid or testPull or testing) and Enum.EncounterTimelineViewType.None or nil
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
    for id in pairs(shown) do Release(id) end
    if not Active() then
        Stop()
    elseif C_EncounterTimeline.HasAnyEvents() then
        Start()
    end
    if Display.IsUnlocked("BossBar") and not next(shown) then ShowSamples() end
end

function BossBars.IsTesting()
    return testing
end

function BossBars.Test()
    if testing then
        testTicker:Cancel()
        C_EncounterTimeline.CancelEditModeEvents()
        testing = false
        Apply()
        RT.Fire("BossBarsTest", false)
        return
    end
    testing = true
    Apply()
    testTicker = C_Timer.NewTicker(C_EncounterTimeline.AddEditModeEvents(), function()
        C_EncounterTimeline.AddEditModeEvents()
    end)
    Start()
    RT.Fire("BossBarsTest", true)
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
RT.Listen("TestPullStarted", function()
    testPull = true
    Apply()
end)
RT.Listen("TestEnded", function()
    if not testPull then return end
    testPull = false
    Apply()
end)
RT.Listen("ProfileChanged", Apply)
RT.Listen("Unlocked", function()
    if Display.IsUnlocked("BossBar") and not next(shown) then ShowSamples() else HideSamples() end
end)
RT.OnReady(function()
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
    inRaid = RT.InRaidInstance()
    Apply()
end)
