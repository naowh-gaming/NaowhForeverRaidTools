-- AuraTrackingPage.lua: the Tracking tab of Auras: the switches as a settings card, the list of aura displays and the cards that edit the selected one.
local _, RT = ...

local AuraTracking, UI = RT.AuraTracking, RT.UI
local Paint, Label, Button = UI.Paint, UI.Label, UI.Button
local PANEL, PANEL2, RAISED, RULE, INK, MUTE, AIR = UI.PANEL, UI.PANEL2, UI.RAISED, UI.RULE, UI.INK, UI.MUTE, UI.AIR
local PAD, GAP = UI.PAD, UI.GAP

local KEY, EDIT_KEY = "Auras/Tracking", "Auras/Tracking display"
local BELOW_HEIGHT = 520
local PANEL_PAD = 12
local ROW_HEIGHT, MAX_ROWS = 30, 9

local LEAD = "Rows of buff or debuff icons, drawn by the game itself so they keep working in raid combat."
local TEXT_DISPLAYS = "DISPLAYS"
local TEXT_NEW, TEXT_DELETE = "New display", "Delete"
local TEXT_CONFIRM_DELETE = "Delete the display \"%s\"?"
local TEXT_NONE = "No displays yet. Press New display: it starts as your own debuffs."
local TEXT_OFF = "OFF"
local TEXT_TOO_MANY = "Only the first %d displays are listed."
local TEXT_LIMITS = "Place a display with Size and Move in the title bar, then drag its yellow box.\n\n"
    .. "A rule of the game: a debuff on you or on another friendly player cannot be picked by spell ID. "
    .. "Leave Spell IDs empty to show every debuff, or show Boss debuffs. Spell IDs do work for buffs, and for debuffs on an enemy."

local selected
local edit = { listeners = {} }

function edit.Get(key) return selected and selected[key] end
function edit.Raw() end
function edit.Default() end
function edit.OnChange(fn) edit.listeners[#edit.listeners + 1] = fn end

function edit.Set(key, value)
    selected[key] = value
    RT.Fire("SettingsChanged")
end

local GENERAL = { title = "AURA TRACKING", rows = {
    { "toggle", "enabled", "Show aura displays" },
    { "toggle", "raidOnly", "Only inside raids" },
} }
local EDITOR = {
    { title = "WHAT IT SHOWS", rows = {
        { "text", "name", "Name" },
        { "toggle", "enabled", "Use this display" },
        { "dropdown", "unit", "Whose auras", { "Player", "Target", "Focus" } },
        { "dropdown", "kind", "Show", { "Debuffs", "Buffs", "Boss debuffs" } },
        { "toggle", "mine", "Only the ones I cast" },
        { "text", "spellIDs", "Spell IDs, with commas" },
    } },
    { title = "HOW IT LOOKS", rows = {
        { "slider", "max", "Most icons", 1, 20, 1 },
        { "slider", "size", "Icon size", 16, 100, 1 },
        { "dropdown", "grow", "Grow direction", { "Right", "Left", "Down", "Up" } },
    } },
}

local page, rows, none, deleteButton, editor, limits

local function Refresh()
    local list = AuraTracking.List()
    local found = false
    for i = 1, #list do
        if list[i] == selected then found = true end
    end
    if not found then selected = list[1] end
    for i = 1, MAX_ROWS do
        local row, display = rows[i], list[i]
        row:SetShown(display ~= nil)
        if display then
            row.display = display
            row.name:SetText(display.name)
            row.tag:SetText(display.enabled and (display.unit .. " " .. display.kind):upper() or TEXT_OFF)
            local on = display == selected
            Paint(row, on and RAISED or PANEL, on and AIR or PANEL)
        end
    end
    rows.more:SetShown(#list > MAX_ROWS)
    none:SetShown(not selected)
    deleteButton:SetShown(selected ~= nil)
    editor:SetShown(selected ~= nil)
    limits:SetShown(selected ~= nil)
    for i = 1, #edit.listeners do edit.listeners[i]() end
end

local function Select(display)
    local focus = GetCurrentKeyBoardFocus()
    if focus then focus:ClearFocus() end
    selected = display
    Refresh()
end

local function BuildList()
    local panel = CreateFrame("Frame", nil, page, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", PAD, 0)
    panel:SetPoint("BOTTOMLEFT", PAD, PAD)
    panel:SetWidth(UI.GROUP_WIDTH)
    Paint(panel, PANEL2, RULE)
    local heading = Label(panel, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    heading:SetText(TEXT_DISPLAYS)
    local top = PANEL_PAD + UI.BODY_SIZE + GAP * 2
    rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, panel, "BackdropTemplate")
        row:SetPoint("TOPLEFT", PANEL_PAD, -(top + (i - 1) * (ROW_HEIGHT + 2)))
        row:SetPoint("RIGHT", -PANEL_PAD, 0)
        row:SetHeight(ROW_HEIGHT)
        row.tag = Label(row, UI.SMALL_SIZE, MUTE)
        row.tag:SetPoint("RIGHT", -10, 0)
        row.name = Label(row, UI.BODY_SIZE, INK)
        row.name:SetPoint("LEFT", 10, 0)
        row.name:SetPoint("RIGHT", row.tag, "LEFT", -GAP, 0)
        row.name:SetWordWrap(false)
        row:SetScript("OnClick", function(self) Select(self.display) end)
        rows[i] = row
    end
    rows.more = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    rows.more:SetPoint("TOPRIGHT", -PANEL_PAD, -PANEL_PAD)
    rows.more:SetText(TEXT_TOO_MANY:format(MAX_ROWS))
    local new = Button(panel, TEXT_NEW, true, function() Select(AuraTracking.Add()) end)
    new:SetPoint("BOTTOMLEFT", PANEL_PAD, PANEL_PAD)
    deleteButton = Button(panel, TEXT_DELETE, false, function()
        local entry = selected
        UI.Confirm(TEXT_CONFIRM_DELETE:format(entry.name), function()
            AuraTracking.Remove(entry)
            Select(nil)
        end)
    end)
    deleteButton.fixed = true
    deleteButton:SetWidth(80)
    deleteButton:SetPoint("LEFT", new, "RIGHT", GAP, 0)
end

local function Build(parent)
    page = parent
    BuildList()
    editor = CreateFrame("Frame", nil, page)
    editor:SetPoint("TOPLEFT", PAD + UI.GROUP_STEP - UI.CONTENT_PAD, UI.CONTENT_PAD / 2)
    editor:SetWidth(page:GetWidth() - PAD * 2 - UI.GROUP_STEP + UI.CONTENT_PAD * 2)
    RT.Window.Settings(editor, EDIT_KEY)
    none = Label(page, UI.BODY_SIZE, MUTE)
    none:SetPoint("TOPLEFT", PAD + UI.GROUP_STEP, -PAD)
    none:SetText(TEXT_NONE)
    limits = Label(page, UI.SMALL_SIZE + 1, MUTE)
    limits:SetPoint("TOPLEFT", editor, "BOTTOMLEFT", UI.CONTENT_PAD, 0)
    limits:SetPoint("RIGHT", -PAD, 0)
    limits:SetSpacing(2)
    limits:SetText(TEXT_LIMITS)
end

local function RefreshIfShown()
    if page and page:IsVisible() then Refresh() end
end

UI.DeclareGroups(KEY, RT.SettingsStore("auraTracking"), { GENERAL })
UI.DeclareGroups(EDIT_KEY, edit, EDITOR)
RT.Window.AddPage("auratracking", "Tracking", { settings = KEY, lead = LEAD, Build = Build, belowHeight = BELOW_HEIGHT,
    Show = Refresh })
RT.Listen("ProfileChanged", RefreshIfShown)
RT.Listen("SettingsChanged", RefreshIfShown)
