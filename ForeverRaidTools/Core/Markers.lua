-- Markers.lua: the marker bar. Each symbol marks your target with a left-click and places its world marker with a right-click; Ready Check and Pull sit at the end.
local _, RT = ...

local Display = RT.Display

local SHEET = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
local CLEAR = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local NAMES = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
-- World markers are numbered by flare colour, not by the symbol each flare carries.
local WORLD = { 5, 6, 3, 2, 7, 1, 4, 8 }
local TIP_MARKER = {
    { "Left-click", "Mark your target" }, { "Right-click", "Place the world marker" },
    { "Shift-left-click", "Clear your target's marker" }, { "Shift-right-click", "Clear this world marker" },
}
local TIP_CLEAR = { { "Left-click", "Clear your target's marker" }, { "Right-click", "Clear every world marker" } }
local TIP_READY = { { "Click", "Start a ready check" } }
local TIP_PULL = { { "Click", "Start the pull timer" } }
local TEXT_CLEAR, TEXT_READY, TEXT_PULL = "Clear markers", "Ready check", "Pull timer"
local SHOW, HIDE = "show", "hide"
local DRIVERS = { ["In a raid"] = "[group:raid] show; hide", ["In a group"] = "[group] show; hide", Always = SHOW }
local PAD, DIVIDER_GAP = 4, 6
local REST_ALPHA, NO_LEAD_ALPHA = 0.8, 0.35
local LINE_HEIGHT = 2
local ACCENT = { 0, 0.569, 0.929 }
local RAISED = { 0.110, 0.122, 0.149 }
local INK = { 0.961, 0.965, 0.973 }
local TEXT_SIZE = 11
-- World markers change after the click lands, and no event tells the bar.
local WORLD_REPAINT = 0.5

RT.Markers = { VISIBILITY = { "In a raid", "In a group", "Always" } }

local bar, back, divider
local symbols, utilities = {}, {}
local events = CreateFrame("Frame")

-- In a raid only the leader and assistants can place markers.
local function Allowed()
    return not IsInRaid() or RT.CanLead()
end

local function RestAlpha()
    return Allowed() and REST_ALPHA or NO_LEAD_ALPHA
end

local function OnEnter(self)
    if Allowed() then self.icon:SetAlpha(1) end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(self.title, 1, 1, 1)
    for _, row in ipairs(self.tip) do GameTooltip:AddDoubleLine(row[1], row[2], ACCENT[1], ACCENT[2], ACCENT[3], 1, 1, 1) end
    GameTooltip:Show()
end

local function OnLeave(self)
    self.icon:SetAlpha(RestAlpha())
    GameTooltip:Hide()
end

local function Symbol(index)
    local b = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate")
    -- Toggles act on one phase only, and without useOnKeyDown the button follows the ActionButtonUseKeyDown CVar.
    b:RegisterForClicks("AnyDown")
    b:SetAttribute("useOnKeyDown", true)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b:SetAttribute("type1", "raidtarget")
    b:SetAttribute("shift-type1", "raidtarget")
    b:SetAttribute("shift-action1", "clear")
    b:SetAttribute("type2", "worldmarker")
    b:SetAttribute("shift-type2", "worldmarker")
    b:SetAttribute("shift-action2", "clear")
    if index then
        b.icon:SetTexture(SHEET)
        SetRaidTargetIconTexture(b.icon, index)
        b:SetAttribute("marker1", index)
        b:SetAttribute("action1", "toggle")
        b:SetAttribute("marker2", WORLD[index])
        b:SetAttribute("action2", "set")
        b:SetAttribute("shift-marker2", WORLD[index])
        b.world, b.title, b.tip = WORLD[index], NAMES[index], TIP_MARKER
        -- The marker-down line sits on its own frame: SetAlphaFromBoolean takes the game's answer even when it is secret.
        b.line = CreateFrame("Frame", nil, b)
        b.line:SetAllPoints()
        b.line:SetAlpha(0)
        local line = b.line:CreateTexture(nil, "OVERLAY")
        line:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 1, -1)
        line:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", -1, -1)
        line:SetHeight(LINE_HEIGHT)
        line:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3])
    else
        b.icon:SetTexture(CLEAR)
        b:SetAttribute("action1", "clear")
        b:SetAttribute("action2", "clear")
        b.title, b.tip = TEXT_CLEAR, TIP_CLEAR
    end
    b:SetScript("OnEnter", OnEnter)
    b:SetScript("OnLeave", OnLeave)
    return b
end

local function Utility(label, title, tip, onClick)
    local b = CreateFrame("Button", nil, bar)
    b:RegisterForClicks("AnyUp")
    local fill = b:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(RAISED[1], RAISED[2], RAISED[3])
    b.icon = b:CreateFontString(nil, "OVERLAY")
    b.icon:SetPoint("CENTER")
    b.icon:SetFont(RT.Media.Font(), TEXT_SIZE, "")
    b.icon:SetTextColor(INK[1], INK[2], INK[3])
    b.icon:SetText(label)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.25)
    b.title, b.tip = title, tip
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", OnEnter)
    b:SetScript("OnLeave", OnLeave)
    return b
end

local function Build()
    bar = CreateFrame("Frame", nil, UIParent)
    back = Display.Backing(bar, bar)
    for i = 1, #NAMES do symbols[i] = Symbol(i) end
    symbols[#NAMES + 1] = Symbol(nil)
    divider = bar:CreateTexture(nil, "ARTWORK")
    divider:SetWidth(1)
    divider:SetColorTexture(INK[1], INK[2], INK[3], 0.15)
    utilities[1] = Utility("RC", TEXT_READY, TIP_READY, function() DoReadyCheck() end)
    utilities[2] = Utility("Pull", TEXT_PULL, TIP_PULL, function() RT.RaidTools.Pull() end)
end

local function Paint()
    if not bar then return end
    local alpha = RestAlpha()
    for _, b in ipairs(symbols) do
        b.icon:SetAlpha(alpha)
        if b.world then
            local down = IsRaidMarkerActive(b.world)
            b.icon:SetDesaturation(C_CurveUtil.EvaluateColorValueFromBoolean(down, 1, 0))
            b.line:SetAlphaFromBoolean(down, 1, 0)
        end
    end
    for _, b in ipairs(utilities) do b.icon:SetAlpha(alpha) end
end

local function Layout()
    local style = RT.Settings().markers
    local size, step = style.size, style.size + style.spacing
    for i, b in ipairs(symbols) do
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", (i - 1) * step, 0)
    end
    local width = #symbols * step - style.spacing
    divider:SetShown(style.utility)
    divider:ClearAllPoints()
    divider:SetPoint("TOPLEFT", width + DIVIDER_GAP, -PAD)
    divider:SetHeight(size - PAD * 2)
    for i, b in ipairs(utilities) do
        b:SetSize(size * 1.5, size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", width + DIVIDER_GAP * 2 + (i - 1) * (size * 1.5 + style.spacing), 0)
        b:SetShown(style.utility)
    end
    if style.utility then width = width + DIVIDER_GAP * 2 + #utilities * (size * 1.5 + style.spacing) - style.spacing end
    bar:SetSize(width, size)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", Display.Anchor("Markers"), "TOPLEFT")
    Display.StyleBacking(back, style)
    Display.ShowBacking(back, true)
    local shown = not style.enabled and HIDE or Display.IsUnlocked("Markers") and SHOW or DRIVERS[style.visibility]
    RegisterStateDriver(bar, "visibility", shown)
    Paint()
end

-- Secure buttons can only be made, sized and shown out of combat.
local function Apply()
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if not bar then
        Build()
        for _, b in ipairs(symbols) do
            b:SetScript("PostClick", function()
                Paint()
                C_Timer.After(WORLD_REPAINT, Paint)
            end)
        end
    end
    Layout()
end

events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then Apply() else Paint() end
end)

RT.Listen("SettingsChanged", Apply)
RT.Listen("ProfileChanged", Apply)
RT.Listen("Unlocked", Apply)
RT.OnReady(function()
    Apply()
    events:RegisterEvent("RAID_TARGET_UPDATE")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("PARTY_LEADER_CHANGED")
end)
