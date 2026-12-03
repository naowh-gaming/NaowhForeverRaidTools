-- Markers.lua: the target marker and world marker bars. A click marks your target or places that world marker; right-click clears it.
local _, RT = ...

local Display = RT.Display

local ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_%d"
local CLEAR = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local ORDER = { 8, 7, 6, 5, 4, 3, 2, 1 }
-- World markers are numbered in their own order: square 1, triangle 2, diamond 3, cross 4, star 5, circle 6, moon 7, skull 8.
local WORLD = { [8] = 8, [7] = 4, [6] = 1, [5] = 7, [4] = 2, [3] = 3, [2] = 6, [1] = 5 }
local IN_GROUP, SHOW, HIDE = "[group] show; hide", "show", "hide"
local HIGHLIGHT_ALPHA = 0.3

local bars = {}
local events = CreateFrame("Frame")

local function TargetClick(self, button)
    SetRaidTarget("target", (self.icon and button ~= "RightButton") and self.icon or 0)
end

local function NewBar(kind, setting, secure)
    local bar = CreateFrame("Frame", nil, UIParent)
    bar.kind, bar.setting, bar.buttons = kind, setting, {}
    for i = 1, #ORDER + 1 do
        local icon = ORDER[i]
        local b = CreateFrame("Button", nil, bar, secure and "SecureActionButtonTemplate" or nil)
        b:RegisterForClicks("AnyUp")
        local texture = b:CreateTexture(nil, "ARTWORK")
        texture:SetAllPoints()
        texture:SetTexture(icon and ICON:format(icon) or CLEAR)
        local highlight = b:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(1, 1, 1, HIGHLIGHT_ALPHA)
        if secure then
            b:SetAttribute("type", "worldmarker")
            b:SetAttribute("marker", icon and WORLD[icon])
            b:SetAttribute("action", icon and "toggle" or "clear")
            b:SetAttribute("action2", "clear")
        else
            b.icon = icon
            b:SetScript("OnClick", TargetClick)
        end
        bar.buttons[i] = b
    end
    return bar
end

local function Layout(bar)
    local style, on = RT.Settings().markers, RT.Settings().tools[bar.setting]
    local step = style.size + style.spacing
    for i, b in ipairs(bar.buttons) do
        b:SetSize(style.size, style.size)
        b:ClearAllPoints()
        if style.vertical then b:SetPoint("TOPLEFT", 0, -(i - 1) * step) else b:SetPoint("TOPLEFT", (i - 1) * step, 0) end
    end
    local length = #bar.buttons * step - style.spacing
    bar:SetSize(style.vertical and style.size or length, style.vertical and length or style.size)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", Display.Anchor(bar.kind), "TOPLEFT")
    local shown = not on and HIDE or (Display.IsUnlocked() or not style.groupOnly) and SHOW or IN_GROUP
    RegisterStateDriver(bar, "visibility", shown)
end

-- Secure buttons can only be made, sized and shown out of combat.
local function Apply()
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if not bars[1] then
        bars[1] = NewBar("TargetMarkers", "targetMarkers", false)
        bars[2] = NewBar("WorldMarkers", "worldMarkers", true)
    end
    for _, bar in ipairs(bars) do Layout(bar) end
end

events:SetScript("OnEvent", Apply)

RT.Listen("SettingsChanged", Apply)
RT.Listen("ProfileChanged", Apply)
RT.Listen("Unlocked", Apply)
RT.OnReady(Apply)
