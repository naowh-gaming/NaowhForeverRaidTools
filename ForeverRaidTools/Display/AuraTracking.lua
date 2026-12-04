-- AuraTracking.lua: aura displays: rows of buff or debuff icons the game draws itself, so they keep working when auras are hidden from addons.
local _, RT = ...

local AuraTracking = {}
RT.AuraTracking = AuraTracking

local FONT = STANDARD_TEXT_FONT
local WHITE = "Interface\\Buttons\\WHITE8x8"
local AIR = { 1, 0.784, 0.239 }
local AIR_INK = { 0.141, 0.102, 0 }
local BASE = 40
local SPACING = 2
local EDGE = 1
local COUNT_SIZE = 14
local HANDLE_WIDTH, HANDLE_HEIGHT, HANDLE_FONT = 150, 22, 13
local GROUP = "auras"
local UNITS = { Player = "player", Target = "target", Focus = "focus" }
local NEW_DISPLAY = {
    name = "My debuffs", enabled = true, unit = "Player", kind = "Debuffs", mine = false, spellIDs = "",
    max = 6, size = 40, grow = "Right", x = 0, y = -120,
}
local BOSS_DEBUFFS = {
    name = "Boss debuffs on me", enabled = true, unit = "Player", kind = "Boss debuffs", mine = false, spellIDs = "",
    max = 6, size = 48, grow = "Right", x = 0, y = -180,
}
local FIELDS = { "name", "enabled", "unit", "kind", "mine", "spellIDs", "max", "size", "grow", "x", "y" }

local events = CreateFrame("Frame")
local slots = {}
local applied
local unlocked = false

local function S()
    return RT.Settings().auraTracking
end

function AuraTracking.List()
    return RT.DB().auraDisplays
end

function AuraTracking.Filter(display)
    local filter = display.kind == "Buffs" and "HELPFUL" or "HARMFUL"
    return display.mine and filter .. "|PLAYER" or filter
end

function AuraTracking.Candidates(display)
    if display.kind == "Boss debuffs" then return { isBossAura = true } end
    local ids = AuraTracking.SpellIDs(display.spellIDs)
    return ids and { includeSpellIDs = ids } or nil
end

function AuraTracking.SpellIDs(text)
    local ids, any = {}, false
    for id in (text or ""):gmatch("%d+") do
        ids[tonumber(id)] = true
        any = true
    end
    return any and ids or nil
end

function AuraTracking.Signature(list, settings)
    local parts = { tostring(settings.enabled), tostring(settings.raidOnly) }
    for i = 1, #list do
        for f = 1, #FIELDS do parts[#parts + 1] = tostring(list[i][FIELDS[f]]) end
    end
    return table.concat(parts, "\031")
end

local function InitButton(button)
    button:SetSize(BASE, BASE)
    local edge = button:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", -EDGE, EDGE)
    edge:SetPoint("BOTTOMRIGHT", EDGE, -EDGE)
    edge:SetColorTexture(0, 0, 0)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetIcon(icon)
    local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cooldown:SetAllPoints()
    button:SetDurationCooldown(cooldown)
    local count = cooldown:CreateFontString(nil, "OVERLAY")
    count:SetFont(FONT, COUNT_SIZE, "OUTLINE")
    count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
    button:SetApplicationCount(count)
end

local function Layout(grow)
    local Axis, Direction = AnchorUtil.FlowLayoutAxis, AnchorUtil.FlowDirection
    if grow == "Left" then return Axis.Horizontal, "TOPRIGHT", Direction.Left, Direction.Down end
    if grow == "Down" then return Axis.Vertical, "TOPLEFT", Direction.Right, Direction.Down end
    if grow == "Up" then return Axis.Vertical, "BOTTOMLEFT", Direction.Right, Direction.Up end
    return Axis.Horizontal, "TOPLEFT", Direction.Right, Direction.Down
end

local function PaintHolder(slot)
    local shown = unlocked and slot.display ~= nil
    slot.holder:EnableMouse(shown)
    slot.box:SetShown(shown)
    slot.handle:SetShown(shown)
    if not slot.display then return end
    slot.title:SetText(slot.display.name)
    slot.handle:ClearAllPoints()
    if slot.display.grow == "Up" then
        slot.handle:SetPoint("TOPLEFT", slot.holder, "BOTTOMLEFT")
    else
        slot.handle:SetPoint("BOTTOMLEFT", slot.holder, "TOPLEFT")
    end
end

local function NewSlot()
    local slot = {}
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetMovable(true)
    holder:SetClampedToScreen(true)
    holder:RegisterForDrag("LeftButton")
    local function Start() holder:StartMoving() end
    local function Stop()
        holder:StopMovingOrSizing()
        local x, y = holder:GetCenter()
        local cx, cy = UIParent:GetCenter()
        slot.display.x, slot.display.y = math.floor(x - cx + 0.5), math.floor(y - cy + 0.5)
        applied = nil
        AuraTracking.Apply()
    end
    holder:SetScript("OnDragStart", Start)
    holder:SetScript("OnDragStop", Stop)
    slot.holder = holder
    slot.box = holder:CreateTexture(nil, "BACKGROUND")
    slot.box:SetAllPoints()
    slot.box:SetTexture(WHITE)
    slot.box:SetVertexColor(AIR[1], AIR[2], AIR[3], 0.9)
    local handle = CreateFrame("Frame", nil, holder)
    handle:SetSize(HANDLE_WIDTH, HANDLE_HEIGHT)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", Start)
    handle:SetScript("OnDragStop", Stop)
    local fill = handle:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(AIR[1], AIR[2], AIR[3])
    slot.handle = handle
    slot.title = handle:CreateFontString(nil, "OVERLAY")
    slot.title:SetFont(FONT, HANDLE_FONT, "")
    slot.title:SetTextColor(AIR_INK[1], AIR_INK[2], AIR_INK[3])
    slot.title:SetPoint("CENTER")
    slot.title:SetWidth(HANDLE_WIDTH - 8)
    slot.title:SetWordWrap(false)

    local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    container:SetEditModePreviewEnabled(false)
    container:AddAuraGroup(GROUP, "HARMFUL", {
        maxFrameCount = 1,
        initializeFrame = InitButton,
        layout = { elementWidth = BASE, elementHeight = BASE, elementSpacing = SPACING },
    })
    slot.container = container
    return slot
end

local function Configure(slot, display, active)
    slot.display = display
    PaintHolder(slot)
    local container = slot.container
    if not display then
        container:SetEnabled(false)
        return
    end
    local axis, point, horizontal, vertical = Layout(display.grow)
    slot.holder:ClearAllPoints()
    slot.holder:SetPoint("CENTER", UIParent, "CENTER", display.x, display.y)
    slot.holder:SetSize(display.size, display.size)
    container:ClearAllPoints()
    container:SetPoint(point, slot.holder, point)
    container:SetScale(display.size / BASE)
    container:SetFlowLayoutAxis(axis)
    container:SetFlowLayoutAnchorPoint(point)
    container:SetFlowLayoutGrowthDirection(horizontal, vertical)
    container:SetUnit(UNITS[display.unit])
    container:SetAuraGroupFilterString(GROUP, AuraTracking.Filter(display))
    container:SetAuraGroupMaxFrameCount(GROUP, display.max)
    container:SetAuraGroupCandidateFilters(GROUP, AuraTracking.Candidates(display))
    container:SetEnabled(active and display.enabled)
end

function AuraTracking.Apply()
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    local list, settings = AuraTracking.List(), S()
    local active = settings.enabled and (not settings.raidOnly or RT.InRaidInstance())
    local signature = AuraTracking.Signature(list, settings) .. tostring(active)
    if signature == applied then return end
    applied = signature
    for i = 1, math.max(#list, #slots) do
        slots[i] = slots[i] or NewSlot()
        Configure(slots[i], list[i], active)
    end
    RT.Fire("AuraTrackingChanged")
end

local function Copy(from)
    local display = {}
    for key, value in pairs(from) do display[key] = value end
    return display
end

function AuraTracking.Add(from)
    local display = Copy(from or NEW_DISPLAY)
    table.insert(AuraTracking.List(), display)
    AuraTracking.Apply()
    return display
end

function AuraTracking.Remove(display)
    local list = AuraTracking.List()
    for i = 1, #list do
        if list[i] == display then
            table.remove(list, i)
            break
        end
    end
    AuraTracking.Apply()
end

events:SetScript("OnEvent", AuraTracking.Apply)
RT.Listen("SettingsChanged", AuraTracking.Apply)
RT.Listen("ProfileChanged", AuraTracking.Apply)
RT.Listen("Unlocked", function()
    unlocked = RT.Display.IsUnlocked("Tracked")
    for i = 1, #slots do PaintHolder(slots[i]) end
end)
function AuraTracking.BossDebuffs()
    local list = AuraTracking.List()
    for i = 1, #list do
        if list[i].kind == "Boss debuffs" then return list[i] end
    end
end

function AuraTracking.AddBossDebuffs()
    return AuraTracking.Add(BOSS_DEBUFFS)
end

RT.OnReady(function()
    local db = RT.DB()
    if not db.bossDebuffsAdded then
        db.bossDebuffsAdded = true
        if not AuraTracking.BossDebuffs() then table.insert(AuraTracking.List(), 1, Copy(BOSS_DEBUFFS)) end
    end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
end)
