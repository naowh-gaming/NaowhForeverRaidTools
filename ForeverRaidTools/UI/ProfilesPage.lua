-- ProfilesPage.lua: the Profiles screen: the list of profiles with their actions, and import and export.
local _, RT = ...

local Profiles, UI = RT.Profiles, RT.UI
local Paint, Label, Button, Well = UI.Paint, UI.Label, UI.Button, UI.Well
local PANEL, PANEL2, RAISED, RULE, INK, MUTE, AIR = UI.PANEL, UI.PANEL2, UI.RAISED, UI.RULE, UI.INK, UI.MUTE, UI.AIR
local PAD, GAP = UI.PAD, UI.GAP

local CONTENT_TOP = PAD
local LEFT_WIDTH = 580
local PANEL_PAD = 12
local ROW_HEIGHT, MAX_ROWS = 34, 8
local NAME_WIDTH = 220

local LEAD = "A profile holds every setting in Raid Tools. Build your own, or import one somebody shared."
local TEXT_YOURS = "YOUR PROFILES"
local TEXT_SHARE = "IMPORT AND EXPORT"
local TEXT_SHARE_HELP = "A profile travels as text. Importing saves it as a new profile; your own profiles are left alone."
local TEXT_DATA_HELP = "Export with data adds your boss reminders and aura sounds. Notes are shared from the Notes section."
local TEXT_ACTIVE, TEXT_MAIN = "ACTIVE", "MAIN"
local TEXT_LOAD, TEXT_COPY, TEXT_RESET, TEXT_MAKE_MAIN, TEXT_EVERYWHERE, TEXT_DELETE =
    "Load", "Copy into current", "Reset", "Make main", "Use on all characters", "Delete"
local TEXT_NEW, TEXT_CREATE = "NEW PROFILE", "Create"
local TEXT_IMPORT, TEXT_EXPORT, TEXT_EXPORT_DATA, TEXT_DONE = "Import profile", "Export", "Export with data", "Done"
local TEXT_WITH_ALERTS = "Also import its boss reminders and sounds"
local TEXT_IMPORT_TITLE, TEXT_EXPORT_TITLE = "IMPORT PROFILE", "EXPORT PROFILE"
local TEXT_IMPORT_HELP = "Paste a profile string. It is saved as a new profile, which you can then load."
local TEXT_EXPORT_HELP = "Copy this text with Ctrl+C and share it."
local TEXT_IMPORTED = "Profile \"%s\" imported. Select it and press Load to use it."
local TEXT_IMPORTED_ALERTS = "Profile \"%s\" and %d boss reminders imported. Select it and press Load to use it."
local TEXT_LOADED = "Profile \"%s\" loaded."
local TEXT_MAIN_NOTE = "The main profile loads by itself on any new character. It and the active profile cannot be deleted."
local TEXT_TOO_MANY = "Only the first %d profiles are listed."

local page, rows, popup, nameBox, withAlerts
local actions = {}
local selected
local importAlerts = true

local function Refresh()
    local list = Profiles.List()
    local active, main = Profiles.Active(), Profiles.Main()
    if not RT.DB().profiles[selected or ""] then selected = active end
    for i = 1, MAX_ROWS do
        local row, name = rows[i], list[i]
        row:SetShown(name ~= nil)
        if name then
            row.profile = name
            row.name:SetText(name)
            row.tag:SetText(name == active and TEXT_ACTIVE or name == main and TEXT_MAIN or "")
            row.tag:SetTextColor(unpack(name == active and AIR or MUTE))
            local on = name == selected
            Paint(row, on and RAISED or PANEL, on and AIR or PANEL)
        end
    end
    rows.more:SetShown(#list > MAX_ROWS)
    actions.load:SetEnabled(selected ~= active)
    actions.copy:SetEnabled(selected ~= active)
    actions.delete:SetEnabled(Profiles.CanDelete(selected))
    actions.main:SetEnabled(selected ~= main)
    for _, button in pairs(actions) do button:SetAlpha(button:IsEnabled() and 1 or 0.4) end
    withAlerts:SetValue(importAlerts)
end

local function Action(parent, key, text, confirm, run)
    local button = Button(parent, text, key == "load", function()
        local name = selected
        local function Go()
            run(name)
            Refresh()
        end
        if confirm then UI.Confirm(confirm:format(name), Go) else Go() end
    end)
    actions[key] = button
    return button
end

local function OnCreate()
    local name = strtrim(nameBox:GetText())
    if name == "" then return end
    selected = Profiles.Create(name)
    nameBox:SetText("")
    nameBox:ClearFocus()
    Refresh()
end

local function OnImport(text)
    if not text:find("%S") then return end
    local name, alerts = Profiles.Import(text, importAlerts)
    if not name then
        RT.Print(alerts)
        return
    end
    selected = name
    RT.Print(alerts > 0 and TEXT_IMPORTED_ALERTS:format(name, alerts) or TEXT_IMPORTED:format(name))
    Refresh()
end

local function Export(withData)
    popup:Open({ title = TEXT_EXPORT_TITLE, help = TEXT_EXPORT_HELP, button = TEXT_DONE, text = Profiles.ExportActive(withData) })
end

local function BuildList()
    local panel = CreateFrame("Frame", nil, page, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", PAD, -CONTENT_TOP)
    panel:SetPoint("BOTTOMLEFT", PAD, PAD)
    panel:SetWidth(LEFT_WIDTH)
    Paint(panel, PANEL2, RULE)
    local heading = Label(panel, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    heading:SetText(TEXT_YOURS)

    local top = PANEL_PAD + UI.BODY_SIZE + GAP * 2
    rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, panel, "BackdropTemplate")
        row:SetPoint("TOPLEFT", PANEL_PAD, -(top + (i - 1) * (ROW_HEIGHT + 2)))
        row:SetPoint("RIGHT", -PANEL_PAD, 0)
        row:SetHeight(ROW_HEIGHT)
        row.name = Label(row, UI.BODY_SIZE, INK)
        row.name:SetPoint("LEFT", 10, 0)
        row.tag = Label(row, UI.SMALL_SIZE, MUTE)
        row.tag:SetPoint("RIGHT", -10, 0)
        row:SetScript("OnClick", function(self)
            selected = self.profile
            Refresh()
        end)
        rows[i] = row
    end
    local below = top + MAX_ROWS * (ROW_HEIGHT + 2) + GAP
    rows.more = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    rows.more:SetPoint("TOPRIGHT", -PANEL_PAD, -PANEL_PAD)
    rows.more:SetText(TEXT_TOO_MANY:format(MAX_ROWS))

    local load = Action(panel, "load", TEXT_LOAD, false, function()
        Profiles.Load(selected)
        RT.Print(TEXT_LOADED:format(selected))
    end)
    load:SetPoint("TOPLEFT", PANEL_PAD, -below)
    local copy = Action(panel, "copy", TEXT_COPY, "Copy \"%s\" over your active profile?",
        function(name) Profiles.CopyIntoActive(name) end)
    copy:SetPoint("LEFT", load, "RIGHT", GAP, 0)
    local reset = Action(panel, "reset", TEXT_RESET, "Reset \"%s\" to the defaults?", function(name) Profiles.Reset(name) end)
    reset:SetPoint("LEFT", copy, "RIGHT", GAP, 0)
    local delete = Action(panel, "delete", TEXT_DELETE, "Delete the profile \"%s\"?", function(name) Profiles.Delete(name) end)
    delete:SetPoint("LEFT", reset, "RIGHT", GAP, 0)
    local main = Action(panel, "main", TEXT_MAKE_MAIN, false, function() Profiles.SetMain(selected) end)
    main:SetPoint("TOPLEFT", load, "BOTTOMLEFT", 0, -GAP)
    local everywhere = Action(panel, "everywhere", TEXT_EVERYWHERE, "Use \"%s\" on all your characters?",
        function(name) Profiles.UseEverywhere(name) end)
    everywhere:SetPoint("LEFT", main, "RIGHT", GAP, 0)
    local note = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    note:SetPoint("TOPLEFT", main, "BOTTOMLEFT", 0, -GAP * 2)
    note:SetPoint("RIGHT", panel, "RIGHT", -PANEL_PAD, 0)
    note:SetText(TEXT_MAIN_NOTE)

    local well = Well(panel)
    well:SetPoint("BOTTOMLEFT", PANEL_PAD, PANEL_PAD)
    well:SetWidth(NAME_WIDTH)
    nameBox = well.box
    nameBox:SetScript("OnEnterPressed", OnCreate)
    local label = Label(panel, UI.SMALL_SIZE, MUTE)
    label:SetPoint("BOTTOMLEFT", well, "TOPLEFT", 0, 4)
    label:SetText(TEXT_NEW)
    local create = Button(panel, TEXT_CREATE, false, OnCreate)
    create:SetPoint("LEFT", well, "RIGHT", GAP, 0)
end

local function BuildShare()
    local panel = CreateFrame("Frame", nil, page, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", PAD + LEFT_WIDTH + GAP * 2, -CONTENT_TOP)
    panel:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    Paint(panel, PANEL2, RULE)
    local heading = Label(panel, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    heading:SetText(TEXT_SHARE)
    local help = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    help:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -GAP)
    help:SetPoint("RIGHT", -PANEL_PAD, 0)
    help:SetText(TEXT_SHARE_HELP)

    local import = Button(panel, TEXT_IMPORT, true, function()
        popup:Open({ title = TEXT_IMPORT_TITLE, help = TEXT_IMPORT_HELP, button = TEXT_IMPORT, onDone = OnImport })
    end)
    import:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -GAP * 3)
    withAlerts = UI.Toggle(panel, function(value) importAlerts = value end)
    withAlerts:SetPoint("TOPLEFT", import, "BOTTOMLEFT", 0, -GAP * 2)
    local alertsLabel = Label(panel, UI.BODY_SIZE, INK)
    alertsLabel:SetPoint("LEFT", withAlerts, "RIGHT", GAP + 2, 0)
    alertsLabel:SetText(TEXT_WITH_ALERTS)

    local export = Button(panel, TEXT_EXPORT, false, function() Export(false) end)
    export:SetPoint("TOPLEFT", withAlerts, "BOTTOMLEFT", 0, -GAP * 4)
    local exportData = Button(panel, TEXT_EXPORT_DATA, false, function() Export(true) end)
    exportData:SetPoint("LEFT", export, "RIGHT", GAP, 0)
    local dataHelp = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    dataHelp:SetPoint("TOPLEFT", export, "BOTTOMLEFT", 0, -GAP * 2)
    dataHelp:SetPoint("RIGHT", panel, "RIGHT", -PANEL_PAD, 0)
    dataHelp:SetText(TEXT_DATA_HELP)
end

local function Build(parent)
    page = parent
    BuildList()
    BuildShare()
    popup = UI.TextPopup(page, "ForeverRaidToolsProfilePopupScroll")
end

RT.Window.AddPage("profiles", "Profiles", {
    lead = LEAD,
    Build = Build,
    Show = function()
        Refresh()
    end,
    Hide = function() popup:Hide() end,
})
