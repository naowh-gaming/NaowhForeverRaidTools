-- AuraSoundsPage.lua: the Sounds tab of Auras: the switches as a settings card, the list of aura sounds and the row that adds one.
local _, RT = ...

local AuraSounds, UI = RT.AuraSounds, RT.UI
local Paint, Label, Button, Well = UI.Paint, UI.Label, UI.Button, UI.Well
local PANEL2, RULE, INK, MUTE = UI.PANEL2, UI.RULE, UI.INK, UI.MUTE
local PAD, GAP = UI.PAD, UI.GAP

local KEY = "Auras/Sounds"
local BELOW_HEIGHT = 380
local PANEL_PAD = 12
local ROW_HEIGHT = 28
local MAX_ROWS = 9
local NAME_WIDTH, EVENT_WIDTH, SOUND_WIDTH, THROTTLE_WIDTH, STATE_WIDTH = 300, 110, 130, 90, 150
local ID_WIDTH = 110
local STATE = {
    on = { "On", UI.GOOD },
    off = { "Off right now", MUTE },
    rejected = { "Refused by the game", UI.BAD },
}

local LEAD = "Play a sound when a buff or debuff lands on you, gains a stack or drops off. The game plays it, so it works in combat."
local TEXT_LIST = "YOUR AURA SOUNDS"
local TEXT_LIST_NOTE = "Kept for all your profiles. Adding the same spell and event again replaces the old row."
local TEXT_SPELL_ID, TEXT_EVENT, TEXT_SOUND, TEXT_THROTTLE = "SPELL ID", "WHEN", "SOUND", "AT MOST EVERY"
local TEXT_ADD, TEXT_REMOVE, TEXT_PLAY, TEXT_IMPORT, TEXT_EXPORT, TEXT_DONE = "Add", "Remove", "Play", "Import", "Export", "Done"
local TEXT_NONE = "No aura sounds yet. Type a spell ID below, pick a sound and press Add."
local TEXT_ROW = "%s  (%d)"
local TEXT_BOSS = "%s  -  %s"
local TEXT_SPELL = "Spell %d"
local TEXT_SECONDS = "%d s"
local TEXT_COUNT = "%d to %d of %d"
local TEXT_IMPORT_TITLE, TEXT_EXPORT_TITLE = "IMPORT AURA SOUNDS", "EXPORT AURA SOUNDS"
local TEXT_IMPORT_HELP = "Paste aura sound lines somebody exported."
local TEXT_EXPORT_HELP = "Copy this text with Ctrl+C and share it."
local TEXT_IMPORTED = "Imported %d aura sounds."

local GROUP = { title = "AURA SOUNDS", rows = {
    { "toggle", "enabled", "Play aura sounds" },
    { "toggle", "raidOnly", "Only inside raids" },
    { "dropdown", "channel", "Sound channel", { "Master", "SFX", "Music", "Ambience", "Dialog" } },
} }

local THROTTLES = {}
for seconds = 0, AuraSounds.MAX_THROTTLE do THROTTLES[#THROTTLES + 1] = TEXT_SECONDS:format(seconds) end

local page, rows, none, count, idBox, eventDropdown, soundDropdown, throttleDropdown, popup
local offset = 0

local function Render()
    local list = AuraSounds.List()
    offset = math.max(0, math.min(offset, #list - MAX_ROWS))
    for i = 1, MAX_ROWS do
        local row, entry = rows[i], list[offset + i]
        row:SetShown(entry ~= nil)
        if entry then
            local state = STATE[AuraSounds.Status(entry)]
            row.entry = entry
            local name = TEXT_ROW:format(C_Spell.GetSpellName(entry.spellID) or TEXT_SPELL:format(entry.spellID), entry.spellID)
            row.name:SetText(entry.boss and TEXT_BOSS:format(entry.boss, name) or name)
            row.event:SetText(entry.event)
            row.sound:SetText(entry.sound)
            row.throttle:SetText(TEXT_SECONDS:format(entry.throttle))
            row.state:SetText(state[1])
            row.state:SetTextColor(state[2][1], state[2][2], state[2][3])
        end
    end
    none:SetShown(#list == 0)
    count:SetShown(#list > MAX_ROWS)
    count:SetText(TEXT_COUNT:format(offset + 1, math.min(offset + MAX_ROWS, #list), #list))
end

local function OnAdd()
    local spellID = tonumber(idBox:GetText())
    if not spellID or spellID <= 0 then
        idBox:SetFocus()
        return
    end
    AuraSounds.Add(math.floor(spellID), eventDropdown.value, soundDropdown.value, tonumber(throttleDropdown.value:match("%d+")))
    idBox:SetText("")
    idBox:ClearFocus()
end

local function Cell(row, width, x, colour)
    local cell = Label(row, UI.BODY_SIZE, colour)
    cell:SetPoint("LEFT", x, 0)
    cell:SetWidth(width - GAP)
    cell:SetWordWrap(false)
    return cell, x + width
end

local function BuildList()
    local panel = CreateFrame("Frame", nil, page, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", PAD, 0)
    panel:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    Paint(panel, PANEL2, RULE)
    local heading = Label(panel, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    heading:SetText(TEXT_LIST)
    local note = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    note:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -GAP)
    note:SetText(TEXT_LIST_NOTE)
    local export = Button(panel, TEXT_EXPORT, false, function()
        popup:Open({ title = TEXT_EXPORT_TITLE, help = TEXT_EXPORT_HELP, button = TEXT_DONE, text = AuraSounds.Export() })
    end)
    export:SetPoint("TOPRIGHT", -PANEL_PAD, -PANEL_PAD)
    local import = Button(panel, TEXT_IMPORT, false, function()
        popup:Open({ title = TEXT_IMPORT_TITLE, help = TEXT_IMPORT_HELP, button = TEXT_IMPORT, onDone = function(text)
            RT.Print(TEXT_IMPORTED:format(AuraSounds.Import(text)))
        end })
    end)
    import:SetPoint("RIGHT", export, "LEFT", -GAP, 0)

    local top = PANEL_PAD + UI.BODY_SIZE + GAP + UI.SMALL_SIZE + 3 + GAP * 2
    rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, panel)
        row:SetPoint("TOPLEFT", PANEL_PAD, -(top + (i - 1) * ROW_HEIGHT))
        row:SetPoint("RIGHT", -PANEL_PAD, 0)
        row:SetHeight(ROW_HEIGHT)
        local x = 0
        row.name, x = Cell(row, NAME_WIDTH, x, INK)
        row.event, x = Cell(row, EVENT_WIDTH, x, MUTE)
        row.sound, x = Cell(row, SOUND_WIDTH, x, INK)
        row.throttle, x = Cell(row, THROTTLE_WIDTH, x, MUTE)
        row.state = Cell(row, STATE_WIDTH, x, MUTE)
        local remove = Button(row, TEXT_REMOVE, false, function() AuraSounds.Remove(row.entry) end)
        remove:SetPoint("RIGHT")
        local play = Button(row, TEXT_PLAY, false, function() AuraSounds.Play(row.entry.sound) end)
        play:SetPoint("RIGHT", remove, "LEFT", -GAP, 0)
        rows[i] = row
    end
    none = Label(panel, UI.BODY_SIZE, MUTE)
    none:SetPoint("TOPLEFT", PANEL_PAD, -(top + 6))
    none:SetText(TEXT_NONE)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta
        Render()
    end)

    local x = PANEL_PAD
    local function Caption(text, width)
        local label = Label(panel, UI.SMALL_SIZE, MUTE)
        label:SetPoint("BOTTOMLEFT", x, PANEL_PAD + UI.BUTTON_HEIGHT + 4)
        label:SetText(text)
        local at = x
        x = x + width + GAP
        return at
    end
    local idWell = Well(panel)
    idWell:SetWidth(ID_WIDTH)
    idWell:SetPoint("BOTTOMLEFT", Caption(TEXT_SPELL_ID, ID_WIDTH), PANEL_PAD)
    idBox = idWell.box
    idBox:SetScript("OnEnterPressed", OnAdd)
    eventDropdown = UI.Dropdown(panel, AuraSounds.EVENTS, nil, function() end)
    eventDropdown:SetWidth(EVENT_WIDTH)
    eventDropdown:SetPoint("BOTTOMLEFT", Caption(TEXT_EVENT, EVENT_WIDTH), PANEL_PAD)
    soundDropdown = UI.Dropdown(panel, AuraSounds.SOUNDS, nil, AuraSounds.Play)
    soundDropdown:SetWidth(SOUND_WIDTH)
    soundDropdown:SetPoint("BOTTOMLEFT", Caption(TEXT_SOUND, SOUND_WIDTH), PANEL_PAD)
    throttleDropdown = UI.Dropdown(panel, THROTTLES, nil, function() end)
    throttleDropdown:SetWidth(THROTTLE_WIDTH)
    throttleDropdown:SetPoint("BOTTOMLEFT", Caption(TEXT_THROTTLE, THROTTLE_WIDTH), PANEL_PAD)
    local add = Button(panel, TEXT_ADD, true, OnAdd)
    add:SetPoint("BOTTOMLEFT", x, PANEL_PAD)
    count = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    count:SetPoint("BOTTOMRIGHT", -PANEL_PAD, PANEL_PAD + 6)
end

local function Build(parent, holder)
    page = parent
    BuildList()
    popup = UI.TextPopup(holder, "ForeverRaidToolsAuraSoundPopupScroll")
end

local function RefreshIfShown()
    if page and page:IsVisible() then Render() end
end

UI.DeclareGroups(KEY, RT.SettingsStore("auraSounds"), { GROUP })
RT.Window.AddPage("aurasounds", "Sounds", { settings = KEY, lead = LEAD, Build = Build, belowHeight = BELOW_HEIGHT,
    Show = Render })
RT.Listen("ProfileChanged", RefreshIfShown)
RT.Listen("AuraSoundsChanged", RefreshIfShown)
