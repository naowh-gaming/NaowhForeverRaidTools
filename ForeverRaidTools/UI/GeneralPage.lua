-- GeneralPage.lua: the General tab: the minimap button and the window size as a settings card, and the list of chat commands.
local _, RT = ...

local UI, Display = RT.UI, RT.Display
local Paint, Label = UI.Paint, UI.Label
local PANEL2, RULE, INK, MUTE, AIR = UI.PANEL2, UI.RULE, UI.INK, UI.MUTE, UI.AIR
local PAD, GAP = UI.PAD, UI.GAP

local KEY = "Profiles/General"
local BELOW_HEIGHT = 250
local PANEL_PAD = 12
local ROW_HEIGHT = 26
local COMMAND_WIDTH = 150

local LEAD = "The window itself. Speech is under All reminders, on the Speech tab."
local TEXT_COMMANDS = "CHAT COMMANDS"

local GROUP = { title = "ADDON", rows = {
    { "toggle", "minimap", "Show the minimap button" },
    { "dropdown", "scale", "Window size", RT.WINDOW_SCALES },
    { "recording" },
    { "button", "Size and Move", function()
        if Display.IsUnlocked() then Display.Lock() else Display.Unlock() end
    end, "Move" },
} }

local TEXT_RECORDING = "Record raid boss pulls for the built-in boss times"

local page

local function BuildCommands()
    local help = RT.CommandHelp
    local panel = CreateFrame("Frame", nil, page, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", PAD, 0)
    panel:SetPoint("RIGHT", -PAD, 0)
    Paint(panel, PANEL2, RULE)
    local heading = Label(panel, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    heading:SetText(TEXT_COMMANDS)
    local top = PANEL_PAD + UI.BODY_SIZE + GAP * 2
    for i = 1, #help do
        local command, what = help[i]:match("^(.-) %- (.*)$")
        local y = -(top + (i - 1) * ROW_HEIGHT)
        local left = Label(panel, UI.BODY_SIZE, AIR)
        left:SetPoint("TOPLEFT", PANEL_PAD, y)
        left:SetText(command)
        local right = Label(panel, UI.BODY_SIZE, MUTE)
        right:SetPoint("TOPLEFT", PANEL_PAD + COMMAND_WIDTH, y)
        right:SetPoint("RIGHT", -PANEL_PAD, 0)
        right:SetWordWrap(false)
        right:SetText(what)
    end
    panel:SetHeight(top + #help * ROW_HEIGHT + PANEL_PAD)
end

local function Build(parent)
    page = parent
    BuildCommands()
end

-- Saved for the whole account, not per profile.
function UI.SettingRows.recording()
    return { key = "recording", label = TEXT_RECORDING, toggle = true,
        get = function() return RT.DB().recording end,
        set = function(on) RT.DB().recording = on end }
end

UI.DeclareGroups(KEY, RT.SettingsStore("general"), { GROUP })
RT.Window.AddPage("general", "General", { settings = KEY, lead = LEAD, Build = Build, belowHeight = BELOW_HEIGHT })
