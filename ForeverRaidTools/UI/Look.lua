-- Look.lua: the panel that opens beside a display when its Edit button is pressed while displays are unlocked: that display's font, size, colours, texture, width and height.
local _, RT = ...

local UI = RT.UI

local PANEL_GAP = 60
local CLOSE_INSET = 8
local TEXT_CLOSE = "Close"

local LOOKS = {
    Text = { store = "text", group = { title = "TEXT REMINDERS", rows = {
        { "font", "font", "Font" },
        { "slider", "size", "Font size", 10, 80, 1 },
        { "colour", "colour", "Text colour" },
        { "slider", "spacing", "Spacing", -5, 20, 1 },
        { "backing", "back", "Background texture" },
        { "colour", "backColour", "Background colour" },
        { "toggle", "border", "Border" },
        { "dropdown", "borderStyle", "Border style", RT.Media.BORDERS },
    } } },
    Bar = { store = "bar", group = { title = "BAR REMINDERS", rows = {
        { "texture", "texture", "Bar texture" },
        { "colour", "fill", "Bar colour" },
        { "slider", "width", "Width", 80, 500, 1 },
        { "slider", "height", "Height", 10, 100, 1 },
        { "font", "font", "Font" },
        { "slider", "size", "Font size", 8, 40, 1 },
        { "colour", "ink", "Text colour" },
        { "toggle", "border", "Border" },
        { "dropdown", "borderStyle", "Border style", RT.Media.BORDERS },
    } } },
    Icon = { store = "icon", group = { title = "ICON REMINDERS", rows = {
        { "slider", "width", "Width", 20, 200, 1 },
        { "slider", "height", "Height", 20, 200, 1 },
        { "font", "font", "Font" },
        { "colour", "ink", "Text colour" },
        { "slider", "size", "Name font size", 8, 40, 1 },
        { "slider", "timerSize", "Timer font size", 8, 60, 1 },
        { "toggle", "border", "Border" },
        { "dropdown", "borderStyle", "Border style", RT.Media.BORDERS },
    } } },
    Circle = { store = "circle", group = { title = "CIRCLE REMINDERS", rows = {
        { "dropdown", "shape", "Shape", RT.Media.SHAPES },
        { "slider", "size", "Size", 30, 300, 1 },
        { "colour", "colour", "Ring colour" },
        { "font", "font", "Font" },
        { "colour", "ink", "Text colour" },
        { "slider", "textSize", "Name font size", 8, 40, 1 },
        { "slider", "timerSize", "Timer font size", 8, 80, 1 },
    } } },
    Notice = { store = "notice", group = { title = "READY CHECK TEXT", rows = {
        { "font", "font", "Font" },
        { "slider", "size", "Font size", 10, 40, 1 },
        { "colour", "colour", "Text colour" },
        { "backing", "back", "Background texture" },
        { "colour", "backColour", "Background colour" },
        { "toggle", "border", "Border" },
        { "dropdown", "borderStyle", "Border style", RT.Media.BORDERS },
    } } },
    Interrupt = { store = "interrupt", group = { title = "INTERRUPTS", rows = {
        { "texture", "texture", "Box texture" },
        { "slider", "width", "Box width", 20, 200, 1 },
        { "slider", "height", "Box height", 20, 200, 1 },
        { "font", "font", "Font" },
        { "slider", "numberSize", "Number font size", 8, 120, 1 },
        { "slider", "nameSize", "Name font size", 8, 60, 1 },
        { "toggle", "border", "Border" },
        { "dropdown", "borderStyle", "Border style", RT.Media.BORDERS },
    } } },
    Break = { store = "tools", group = { title = "BREAK TIMER", rows = {
        { "texture", "breakTexture", "Bar texture" },
        { "slider", "breakWidth", "Bar width", 100, 600, 1 },
        { "slider", "breakHeight", "Bar height", 10, 80, 1 },
        { "font", "breakFont", "Font" },
        { "toggle", "breakBorder", "Border" },
        { "dropdown", "breakBorderStyle", "Border style", RT.Media.BORDERS },
    } } },
    BossBar = { store = "bossBar", group = { title = "BOSS BARS", rows = {
        { "texture", "texture", "Bar texture" },
        { "colour", "fill", "Bar colour" },
        { "slider", "width", "Width", 80, 500, 1 },
        { "slider", "height", "Height", 10, 100, 1 },
        { "font", "font", "Font" },
        { "slider", "size", "Font size", 8, 40, 1 },
        { "colour", "ink", "Text colour" },
        { "toggle", "icon", "Show the spell icon" },
        { "toggle", "border", "Border" },
        { "dropdown", "borderStyle", "Border style", RT.Media.BORDERS },
    } } },
    BossEmph = { store = "bossEmph", group = { title = "EMPHASIZED BOSS BARS", rows = {
        { "slider", "at", "Move bars here at (seconds left)", 3, 30, 1 },
        { "texture", "texture", "Bar texture" },
        { "colour", "fill", "Bar colour" },
        { "slider", "width", "Width", 80, 500, 1 },
        { "slider", "height", "Height", 10, 100, 1 },
        { "font", "font", "Font" },
        { "slider", "size", "Font size", 8, 40, 1 },
        { "colour", "ink", "Text colour" },
        { "toggle", "icon", "Show the spell icon" },
        { "toggle", "border", "Border" },
        { "dropdown", "borderStyle", "Border style", RT.Media.BORDERS },
    } } },
}

local shown

local function Refresh(look)
    local store = RT.Settings()[look.store]
    for i = 1, #look.controls do look.controls[i].control:SetValue(store[look.controls[i].key]) end
end

local function Close()
    if shown then shown.panel:Hide() end
    shown = nil
end

local function Overlaps(a, b)
    local as, bs = a:GetEffectiveScale(), b:GetEffectiveScale()
    return a:GetLeft() * as < b:GetRight() * bs and a:GetRight() * as > b:GetLeft() * bs
        and a:GetBottom() * as < b:GetTop() * bs and a:GetTop() * as > b:GetBottom() * bs
end

local function KeepClearOfWindow(panel)
    local window = RT.Window.Frame()
    if not (window and window:IsShown() and Overlaps(panel, window)) then return end
    local right = window:GetRight() * window:GetEffectiveScale() / panel:GetEffectiveScale()
    local room = UIParent:GetRight() - right
    panel:ClearAllPoints()
    if room >= panel:GetWidth() + PANEL_GAP then
        panel:SetPoint("TOPLEFT", window, "TOPRIGHT", PANEL_GAP, 0)
    else
        panel:SetPoint("TOPRIGHT", window, "TOPLEFT", -PANEL_GAP, 0)
    end
end

local function Build(look)
    look.controls = {}
    local panel = UI.BuildGroup(UIParent, look.group, function() return RT.Settings()[look.store] end, look.controls)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:SetMovable(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    local close = UI.Button(panel, TEXT_CLOSE, false, Close)
    close:SetPoint("TOPRIGHT", -CLOSE_INSET, -CLOSE_INSET)
    look.panel = panel
end

RT.Listen("AnchorEdit", function(kind, anchor)
    local look = LOOKS[kind]
    local same = shown == look
    Close()
    if same then return end
    if not look.panel then Build(look) end
    look.panel:ClearAllPoints()
    look.panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", PANEL_GAP, 0)
    Refresh(look)
    look.panel:Show()
    KeepClearOfWindow(look.panel)
    look.panel:Raise()
    shown = look
end)
RT.Listen("Unlocked", function(unlocked)
    if not unlocked then Close() end
end)
RT.Listen("ProfileChanged", function()
    if shown then Refresh(shown) end
end)
