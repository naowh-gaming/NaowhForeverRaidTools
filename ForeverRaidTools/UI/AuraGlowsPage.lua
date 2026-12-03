-- AuraGlowsPage.lua: the Glows tab of Auras: the switch as a settings card, the list of glows, the cards that edit the selected one and a sample of its border.
local _, RT = ...

local AuraGlows, UI = RT.AuraGlows, RT.UI
local Paint, Label, Button = UI.Paint, UI.Label, UI.Button
local PANEL, PANEL2, RAISED, RULE, INK, MUTE, AIR = UI.PANEL, UI.PANEL2, UI.RAISED, UI.RULE, UI.INK, UI.MUTE, UI.AIR
local PAD, GAP = UI.PAD, UI.GAP

local KEY, EDIT_KEY = "Auras/Glows", "Auras/Glow"
local BELOW_HEIGHT = 560
local PANEL_PAD = 12
local ROW_HEIGHT = 30
local SAMPLE_WIDTH, SAMPLE_HEIGHT = 120, 48

local LEAD = "A coloured border on the raid frame of anyone who has a kind of aura. The game draws it, so it works in raid combat."
local TEXT_GLOWS = "GLOWS"
local TEXT_NEW, TEXT_DELETE = "New glow", "Delete"
local TEXT_CONFIRM_DELETE = "Delete the glow \"%s\"?"
local TEXT_NONE = "No glows yet. Press New glow: it starts as debuffs you can dispel."
local TEXT_OFF = "OFF"
local TEXT_FULL = "Up to %d glows."
local TEXT_SAMPLE = "Raid frame"
local TEXT_LIMITS = "Glows show on the game's default raid frames, in a raid group.\n\n"
    .. "What each choice watches:\n"
    .. "My dispels - a debuff you can remove yourself.\n"
    .. "Any dispel - a debuff somebody in the raid can remove.\n"
    .. "Boss debuff - a debuff the game marks as coming from a boss.\n"
    .. "Buff by ID - a buff from the Spell IDs box, such as a soulstone.\n\n"
    .. "A rule of the game: a single debuff on a raider cannot be picked by spell ID, only a buff can."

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

local GENERAL = { title = "AURA GLOWS", rows = {
    { "toggle", "enabled", "Show aura glows" },
} }
local EDITOR = {
    { title = "WHAT TO WATCH", rows = {
        { "text", "name", "Name" },
        { "toggle", "enabled", "Use this glow" },
        { "dropdown", "watch", "Glow for", AuraGlows.WATCH },
        { "text", "spellIDs", "Spell IDs, with commas" },
    } },
    { title = "HOW IT LOOKS", rows = {
        { "colour", "colour", "Border colour" },
        { "slider", "size", "Border thickness", 1, 8, 1 },
    } },
}

local page, rows, none, deleteButton, sample, editor, limits

local function PaintSample()
    local colour, size = selected.colour, selected.size
    for e = 1, 4 do sample.edges[e]:SetColorTexture(colour.r, colour.g, colour.b) end
    sample.edges[1]:SetHeight(size)
    sample.edges[2]:SetHeight(size)
    sample.edges[3]:SetWidth(size)
    sample.edges[4]:SetWidth(size)
end

local function Refresh()
    local list = AuraGlows.List()
    local found = false
    for i = 1, #list do
        if list[i] == selected then found = true end
    end
    if not found then selected = list[1] end
    for i = 1, AuraGlows.MAX do
        local row, glow = rows[i], list[i]
        row:SetShown(glow ~= nil)
        if glow then
            row.glow = glow
            row.name:SetText(glow.name)
            row.tag:SetText(glow.enabled and glow.watch:upper() or TEXT_OFF)
            local on = glow == selected
            Paint(row, on and RAISED or PANEL, on and AIR or PANEL)
        end
    end
    none:SetShown(not selected)
    deleteButton:SetShown(selected ~= nil)
    for _, part in ipairs({ editor, sample, limits }) do part:SetShown(selected ~= nil) end
    for i = 1, #edit.listeners do edit.listeners[i]() end
    if selected then PaintSample() end
end

local function Select(glow)
    local focus = GetCurrentKeyBoardFocus()
    if focus then focus:ClearFocus() end
    selected = glow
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
    heading:SetText(TEXT_GLOWS)
    local full = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    full:SetPoint("TOPRIGHT", -PANEL_PAD, -PANEL_PAD)
    full:SetText(TEXT_FULL:format(AuraGlows.MAX))
    local top = PANEL_PAD + UI.BODY_SIZE + GAP * 2
    rows = {}
    for i = 1, AuraGlows.MAX do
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
        row:SetScript("OnClick", function(self) Select(self.glow) end)
        rows[i] = row
    end
    local new = Button(panel, TEXT_NEW, true, function()
        local glow = AuraGlows.Add()
        if glow then Select(glow) end
    end)
    new:SetPoint("BOTTOMLEFT", PANEL_PAD, PANEL_PAD)
    deleteButton = Button(panel, TEXT_DELETE, false, function()
        local entry = selected
        UI.Confirm(TEXT_CONFIRM_DELETE:format(entry.name), function()
            AuraGlows.Remove(entry)
            Select(nil)
        end)
    end)
    deleteButton.fixed = true
    deleteButton:SetWidth(80)
    deleteButton:SetPoint("LEFT", new, "RIGHT", GAP, 0)
end

local function BuildSample()
    sample = CreateFrame("Frame", nil, page, "BackdropTemplate")
    sample:SetSize(SAMPLE_WIDTH, SAMPLE_HEIGHT)
    sample:SetPoint("TOPLEFT", editor, "BOTTOMLEFT", UI.CONTENT_PAD, 0)
    sample.flat = true
    Paint(sample, RAISED, RAISED)
    local text = Label(sample, UI.SMALL_SIZE + 1, MUTE)
    text:SetPoint("CENTER")
    text:SetText(TEXT_SAMPLE)
    sample.edges = {}
    for e = 1, 4 do sample.edges[e] = sample:CreateTexture(nil, "OVERLAY") end
    sample.edges[1]:SetPoint("TOPLEFT")
    sample.edges[1]:SetPoint("TOPRIGHT")
    sample.edges[2]:SetPoint("BOTTOMLEFT")
    sample.edges[2]:SetPoint("BOTTOMRIGHT")
    sample.edges[3]:SetPoint("TOPLEFT")
    sample.edges[3]:SetPoint("BOTTOMLEFT")
    sample.edges[4]:SetPoint("TOPRIGHT")
    sample.edges[4]:SetPoint("BOTTOMRIGHT")
end

local function Build(parent)
    page = parent
    BuildList()
    editor = CreateFrame("Frame", nil, page)
    editor:SetPoint("TOPLEFT", PAD + UI.GROUP_STEP - UI.CONTENT_PAD, UI.CONTENT_PAD / 2)
    editor:SetWidth(page:GetWidth() - PAD * 2 - UI.GROUP_STEP + UI.CONTENT_PAD * 2)
    RT.Window.Settings(editor, EDIT_KEY)
    BuildSample()
    none = Label(page, UI.BODY_SIZE, MUTE)
    none:SetPoint("TOPLEFT", PAD + UI.GROUP_STEP, -PAD)
    none:SetText(TEXT_NONE)
    limits = Label(page, UI.SMALL_SIZE + 1, MUTE)
    limits:SetPoint("TOPLEFT", sample, "BOTTOMLEFT", 0, -GAP * 3)
    limits:SetPoint("RIGHT", -PAD, 0)
    limits:SetSpacing(2)
    limits:SetText(TEXT_LIMITS)
end

local function RefreshIfShown()
    if page and page:IsVisible() then Refresh() end
end

UI.DeclareGroups(KEY, RT.SettingsStore("auraGlows"), { GENERAL })
UI.DeclareGroups(EDIT_KEY, edit, EDITOR)
RT.Window.AddPage("auraglows", "Glows", { settings = KEY, lead = LEAD, Build = Build, belowHeight = BELOW_HEIGHT,
    Show = Refresh })
RT.Listen("ProfileChanged", RefreshIfShown)
RT.Listen("SettingsChanged", RefreshIfShown)
