-- InterruptsPage.lua: the Interrupts screen: the kick display's settings cards and the rotation found in the loaded reminders.
local _, RT = ...

local Interrupts, UI = RT.Interrupts, RT.UI
local Paint, Label = UI.Paint, UI.Label
local PANEL2, RULE, INK, MUTE = UI.PANEL2, UI.RULE, UI.INK, UI.MUTE
local PAD, GAP = UI.PAD, UI.GAP

local KEY = "Interrupts"
local BELOW_HEIGHT = 170
local PANEL_PAD = 12

local LEAD = "Shows whose kick it is. The addon counts casts on one enemy and moves down your kick group each time."
local TEXT_ROTATION = "ROTATION IN THE REMINDERS"
local TEXT_HOW = "Write one line per kick group between intstart and intend in a note, then load it. Everyone in a group must watch the same enemy."
local TEXT_EXAMPLE = "intstart\nGrimtusk Quillon Sorrel\nBrisa Kestrel Fenna\nintend"
local TEXT_YOURS = "Your group: %s   (you kick %s of %d)"
local TEXT_NOT_IN = "You are not in any rotation in the loaded reminders."

local GROUPS = {
    { title = "INTERRUPT DISPLAY", note = "Runs during raid boss fights. Move it with Size and Move.", rows = {
        { "toggle", "enabled", "Show whose kick it is" },
        { "dropdown", "unit", "Count casts on", { "Target", "Focus", "Boss 1" } },
        { "toggle", "speak", "Say \"Kick\" on my turn" },
        { "toggle", "showName", "Show the kicker's name" },
        { "button", "Step the rotation", function() Interrupts.Step() end, "Step" },
    } },
    { title = "SIZE", rows = {
        { "slider", "width", "Box width", 20, 200, 1 },
        { "slider", "height", "Box height", 20, 200, 1 },
        { "texture", "texture", "Box texture" },
        { "font", "font", "Font" },
        { "slider", "numberSize", "Number font size", 8, 120, 1 },
        { "slider", "nameSize", "Name font size", 8, 60, 1 },
        { "toggle", "border", "Black border" },
    } },
    { title = "COLOURS", rows = {
        { "colour", "now", "My kick" },
        { "colour", "next", "I am next" },
        { "colour", "idle", "Not my turn" },
    } },
}

local page, yours

local function Refresh()
    local rotation, index = Interrupts.Rotation()
    yours:SetText(rotation and TEXT_YOURS:format(table.concat(rotation, " > "), index, #rotation) or TEXT_NOT_IN)
end

local function Build(parent)
    page = parent
    local panel = CreateFrame("Frame", nil, page, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", PAD, 0)
    panel:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    Paint(panel, PANEL2, RULE)
    local title = Label(panel, UI.BODY_SIZE, INK)
    title:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    title:SetText(TEXT_ROTATION)
    yours = Label(panel, UI.BODY_SIZE, INK)
    yours:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -GAP * 2)
    yours:SetPoint("RIGHT", -PANEL_PAD, 0)
    local how = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    how:SetPoint("TOPLEFT", yours, "BOTTOMLEFT", 0, -GAP * 2)
    how:SetPoint("RIGHT", -PANEL_PAD, 0)
    how:SetText(TEXT_HOW)
    local example = Label(panel, UI.BODY_SIZE, MUTE)
    example:SetPoint("TOPLEFT", how, "BOTTOMLEFT", 0, -GAP * 2)
    example:SetText(TEXT_EXAMPLE)
end

UI.DeclareGroups(KEY, RT.SettingsStore("interrupt"), GROUPS)
RT.Window.AddPage("interrupts", "Interrupts", { settings = KEY, lead = LEAD, Build = Build, belowHeight = BELOW_HEIGHT,
    Show = Refresh })
RT.Listen("NotesChanged", function()
    if page and page:IsVisible() then Refresh() end
end)
