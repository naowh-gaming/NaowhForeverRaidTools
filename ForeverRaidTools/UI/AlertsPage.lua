-- AlertsPage.lua: the Raids section: each raid's bosses and their abilities to make reminders for, the list of every boss reminder, and the editor for the selected one.
local _, RT = ...

local Alerts, Display, UI = RT.Alerts, RT.Display, RT.UI
local Paint, Label, Button, Well = UI.Paint, UI.Label, UI.Button, UI.Well
local PANEL, RAISED, INK, MUTE, AIR = UI.PANEL, UI.RAISED, UI.INK, UI.MUTE, UI.AIR
local PAD, GAP = UI.PAD, UI.GAP

local LIST_WIDTH = 260
local RIGHT_WIDTH = UI.PAGE_WIDTH - PAD * 3 - LIST_WIDTH
local COLUMNS = 4
local CELL_WIDTH = (RIGHT_WIDTH - GAP * (COLUMNS - 1)) / COLUMNS
local LABEL_HEIGHT = 16
local CELL_HEIGHT = LABEL_HEIGHT + UI.BUTTON_HEIGHT + GAP * 2
local LIST_ROW, LIST_HEAD = 38, 24
local HEAD_TOP = UI.HEAD_SIZE + UI.BODY_SIZE + GAP * 4
local POPUP_WIDTH, POPUP_HEIGHT = 600, 380
local CLASS_IDS = 13

local LEAD = "Every boss reminder you have, from every raid, with Import and Export."
local LEAD_RAID = "Pick a boss, then press + beside an ability to make a reminder for it. Reminders fire at the fight times you set on Trigger."
local MAX_BOSSES = 16
local ROW_ICON = 22
local FACE_ALPHA = 0.9
local TEXT_BACK = "< Bosses"
local TEXT_REMINDERS = "%d reminders"
local TEXT_NO_REMINDERS = "No reminders"
local TEXT_NO_ENCOUNTER = "Encounter ID not known yet: reminders made here fire once an update has it."
local TEXT_NO_ABILITIES = "No abilities known for this boss yet. Press + Reminder and type the spell ID on Display."
local TEXT_OTHER = "OTHER REMINDERS"
local TEXT_ADD_ONE, TEXT_ADD_GENERAL = "+", "+ Reminder"
local TEXT_ABILITY = "Spell %d"
local TEXT_ADD_HELP = "Make a reminder for this ability."
local TEXT_PICK = "No boss reminders yet. Press Create to make one for a boss."
local TEXT_PICK_RAID = "Pick a boss, then press + beside an ability to make a reminder for it."
local TEXT_SEARCH = "SEARCH"
local TEXT_CREATE, TEXT_IMPORT, TEXT_EXPORT_ALL = "Create", "Import", "Export all"
local TEXT_PREVIEW, TEXT_DUPLICATE, TEXT_EXPORT = "Preview", "Duplicate", "Export"
local TEXT_DELETE = "Delete"
local TEXT_CONFIRM_DELETE = "Delete the reminder \"%s\"?"
local TEXT_ENABLED = "Enabled"
local TEXT_BOSS = "Boss %s"
local TEXT_NO_BOSS = "No boss yet"
local TEXT_OFF = "off"
local TEXT_SUB = "%s  -  %s"
local TEXT_DONE, TEXT_CANCEL = "Done", "Cancel"
local TEXT_IMPORT_TITLE, TEXT_EXPORT_TITLE = "IMPORT BOSS REMINDERS", "EXPORT BOSS REMINDERS"
local TEXT_IMPORT_HELP = "Paste boss reminder lines from another player. They are added next to the ones you already have."
local TEXT_EXPORT_HELP = "Copy this text with Ctrl+C and share it."
local TEXT_IMPORTED = "%d boss reminders imported."
local TEXT_TRIGGER_HELP = "Times are seconds into the phase, separated by commas. Only phase 1 fires until phases can be detected."
local TEXT_LOAD_HELP = "Leave a row unticked or empty and it does not limit who sees the reminder."
local TABS = { "Display", "Trigger", "Sound", "Load" }
local TYPES = { "Text", "Bar", "Icon", "Circle" }
local ROLES = { { "tank", "Tank" }, { "healer", "Healer" }, { "dps", "DPS" }, { "melee", "Melee" }, { "ranged", "Ranged" } }
local DEFAULT_COLOUR = { r = 1, g = 0.784, b = 0.239 }

local page, right, empty, title, sub, searchBox
local allPane, raidPane, bossRows, abilityView, abilityTitle, abilityNote, abilityScroll, abilityContent, abilityFace
local entries = {}
local raid, boss
local listScroll, listContent, listRows, listHeads = nil, nil, {}, {}
local enabledToggle, deleteButton
local tabButtons, tabFrames = {}, {}
local controls = {}
local popup
local selected, tab = nil, TABS[1]

local Render, RenderRaid

local function Bind(control, get)
    controls[#controls + 1] = { control = control, get = get }
    return control
end

local function Changed()
    Render()
end

local function Flush()
    for i = 1, #controls do
        local control = controls[i].control
        if control.Commit then
            control.Commit()
            control:ClearFocus()
        end
    end
end

local function Cell(parent, column, line, span, text)
    local x = column * (CELL_WIDTH + GAP)
    local y = -line * CELL_HEIGHT
    local label = Label(parent, UI.SMALL_SIZE, MUTE)
    label:SetPoint("TOPLEFT", x, y)
    label:SetWidth(CELL_WIDTH * span + GAP * (span - 1))
    label:SetWordWrap(false)
    label:SetText(text)
    return x, y - LABEL_HEIGHT, CELL_WIDTH * span + GAP * (span - 1)
end

local function TextCell(parent, column, line, span, text, get, set)
    local x, y, width = Cell(parent, column, line, span, text)
    local well = Well(parent)
    well:SetPoint("TOPLEFT", x, y)
    well:SetWidth(width)
    local box = well.box
    function box:SetValue(value)
        if not self:HasFocus() then self:SetText(tostring(value or "")) end
    end
    function box.Commit()
        if selected then set(selected, strtrim(box:GetText())) end
    end
    box:SetScript("OnEditFocusLost", function()
        box.Commit()
        Changed()
    end)
    return Bind(box, get)
end

local function NumberCell(parent, column, line, text, key, fallback)
    return TextCell(parent, column, line, 1, text,
        function(alert) return alert[key] end,
        function(alert, value) alert[key] = tonumber(value) or fallback end)
end

local function ToggleCell(parent, column, line, span, text, get, set)
    local x = column * (CELL_WIDTH + GAP)
    local y = -line * CELL_HEIGHT - LABEL_HEIGHT
    local toggle = UI.Toggle(parent, function(value)
        if selected then
            Flush()
            set(selected, value)
            Changed()
        end
    end)
    toggle:SetPoint("TOPLEFT", x, y - 5)
    local label = Label(parent, UI.BODY_SIZE, INK)
    label:SetPoint("LEFT", toggle, "RIGHT", GAP + 2, 0)
    label:SetWidth(CELL_WIDTH * span - 30)
    label:SetWordWrap(false)
    label:SetText(text)
    return Bind(toggle, get)
end

local function Heading(parent, line, text)
    local label = Label(parent, UI.SMALL_SIZE, MUTE)
    label:SetPoint("TOPLEFT", 0, -line * CELL_HEIGHT)
    label:SetText(text)
end

local function Help(parent, line, text)
    local label = Label(parent, UI.SMALL_SIZE + 1, MUTE)
    label:SetPoint("TOPLEFT", 0, -line * CELL_HEIGHT)
    label:SetWidth(RIGHT_WIDTH)
    label:SetText(text)
end

local build = {}

function build.Display(parent)
    local x, y, width = Cell(parent, 0, 0, 1, "TYPE")
    local dropdown = UI.Dropdown(parent, TYPES, nil, function(value)
        selected.type = value
        Changed()
    end)
    dropdown:SetPoint("TOPLEFT", x, y)
    dropdown:SetWidth(width)
    Bind(dropdown, function(alert) return alert.type end)
    TextCell(parent, 1, 0, 3, "DISPLAY TEXT: USE {CROSS} FOR MARKERS",
        function(alert) return alert.text end,
        function(alert, value) alert.text = value end)
    TextCell(parent, 0, 1, 1, "SPELL ID: ITS ICON AND NAME",
        function(alert) return alert.spellID end,
        function(alert, value) alert.spellID = tonumber(value) end)
    NumberCell(parent, 1, 1, "SHOW THIS EARLY (S)", "lead", 8)
    ToggleCell(parent, 2, 1, 1, "Own colour",
        function(alert) return alert.colour ~= nil end,
        function(alert, value) alert.colour = value and (alert.colour or DEFAULT_COLOUR) or nil end)
    local sx, sy = Cell(parent, 3, 1, 1, "COLOUR")
    local swatch = UI.Swatch(parent, function(value)
        selected.colour = value
        Changed()
    end)
    swatch:SetPoint("TOPLEFT", sx, sy)
    Bind(swatch, function(alert) return alert.colour or DEFAULT_COLOUR end)
end

function build.Trigger(parent)
    NumberCell(parent, 0, 0, "PHASE", "phase", 1)
    TextCell(parent, 1, 0, 3, "TRIGGER TIMES (SECONDS INTO THE PHASE)",
        function(alert) return Alerts.TimesText(alert.times) end,
        function(alert, value) alert.times = Alerts.Times(value) end)
    Help(parent, 1, TEXT_TRIGGER_HELP)
end

function build.Sound(parent)
    ToggleCell(parent, 0, 0, 1, "Speak it",
        function(alert) return alert.tts end,
        function(alert, value) alert.tts = value end)
    TextCell(parent, 1, 0, 3, "WORDS TO SPEAK: BLANK SPEAKS THE DISPLAY TEXT",
        function(alert) return alert.say end,
        function(alert, value) alert.say = value end)
    NumberCell(parent, 0, 1, "SPEAK AT (S LEFT)", "ttsTimer", 5)
    NumberCell(parent, 1, 1, "COUNTDOWN (S)", "countdown", 0)
end

function build.Load(parent)
    Heading(parent, 0, "ROLES")
    for i = 1, #ROLES do
        local key = ROLES[i][1]
        ToggleCell(parent, (i - 1) % COLUMNS, math.floor((i - 1) / COLUMNS), 1, ROLES[i][2],
            function(alert) return alert.roles[key] end,
            function(alert, value) alert.roles[key] = value or nil end)
    end
    local line = math.ceil(#ROLES / COLUMNS)
    Heading(parent, line, "CLASSES")
    local n = 0
    for id = 1, CLASS_IDS do
        local name, file = GetClassInfo(id)
        if name then
            ToggleCell(parent, n % COLUMNS, line + math.floor(n / COLUMNS), 1, name,
                function(alert) return alert.classes[file] end,
                function(alert, value) alert.classes[file] = value or nil end)
            n = n + 1
        end
    end
    line = line + math.ceil(n / COLUMNS)
    TextCell(parent, 0, line, 4, "CHARACTER NAMES, SEPARATED BY COMMAS",
        function(alert) return alert.names end,
        function(alert, value) alert.names = value end)
    Help(parent, line + 1, TEXT_LOAD_HELP)
end

local function Sorted()
    local filter = searchBox:GetText():lower()
    local list = {}
    for _, alert in ipairs(Alerts.List()) do
        if filter == "" or alert.name:lower():find(filter, 1, true) then list[#list + 1] = alert end
    end
    table.sort(list, function(a, b)
        if a.encounterID ~= b.encounterID then return a.encounterID < b.encounterID end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return list
end

local function BossName(alert)
    return alert.encounterID ~= 0 and TEXT_BOSS:format(alert.encounterID) or TEXT_NO_BOSS
end

local function NewListRow()
    local row = CreateFrame("Button", nil, listContent, "BackdropTemplate")
    row:SetSize(LIST_WIDTH - UI.SCROLL_BAR, LIST_ROW)
    row.name = Label(row, UI.BODY_SIZE, INK)
    row.name:SetPoint("TOPLEFT", 10, -5)
    row.name:SetWidth(LIST_WIDTH - UI.SCROLL_BAR - 20)
    row.name:SetWordWrap(false)
    row.sub = Label(row, UI.SMALL_SIZE, MUTE)
    row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row:SetScript("OnClick", function(self)
        Flush()
        selected = self.alert
        Render()
    end)
    return row
end

local function RenderList()
    local list = Sorted()
    local y, heads, lastBoss = 0, 0, nil
    for i = 1, #list do
        local alert = list[i]
        if alert.encounterID ~= lastBoss then
            lastBoss = alert.encounterID
            heads = heads + 1
            local head = listHeads[heads] or Label(listContent, UI.SMALL_SIZE, MUTE)
            listHeads[heads] = head
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", 4, -(y + 8))
            head:SetText(BossName(alert):upper())
            head:Show()
            y = y + LIST_HEAD
        end
        local row = listRows[i] or NewListRow()
        listRows[i] = row
        row.alert = alert
        row.name:SetText(alert.name)
        row.name:SetTextColor(unpack(alert.enabled and INK or MUTE))
        row.sub:SetText(alert.type .. (alert.enabled and "" or "  -  " .. TEXT_OFF))
        local on = alert == selected
        Paint(row, on and RAISED or PANEL, on and AIR or PANEL)
        row:SetPoint("TOPLEFT", 0, -y)
        row:Show()
        y = y + LIST_ROW + 2
    end
    for i = #list + 1, #listRows do listRows[i]:Hide() end
    for i = heads + 1, #listHeads do listHeads[i]:Hide() end
    listContent:SetHeight(math.max(1, y))
end

function Render()
    if not page or not page:IsVisible() then return end
    allPane:SetShown(raid == nil)
    raidPane:SetShown(raid ~= nil)
    empty:SetText(raid and TEXT_PICK_RAID or TEXT_PICK)
    if raid then RenderRaid() else RenderList() end
    right:SetShown(selected ~= nil)
    empty:SetShown(selected == nil)
    if not selected then return end
    title:SetText(selected.name:upper())
    sub:SetText(TEXT_SUB:format(BossName(selected), selected.group ~= "" and selected.group or selected.type))
    for i = 1, #TABS do
        tabButtons[i]:SetPrimary(TABS[i] == tab)
        tabFrames[i]:SetShown(TABS[i] == tab)
    end
    for i = 1, #controls do controls[i].control:SetValue(controls[i].get(selected)) end
end

local function ShowPopup(importing, text)
    popup.importing = importing
    popup.title:SetText(importing and TEXT_IMPORT_TITLE or TEXT_EXPORT_TITLE)
    popup.help:SetText(importing and TEXT_IMPORT_HELP or TEXT_EXPORT_HELP)
    popup.go:SetLabel(importing and TEXT_IMPORT or TEXT_DONE)
    popup.cancel:SetShown(importing)
    popup.box:SetText(text or "")
    popup:Show()
    popup.box:SetFocus()
    if not importing then popup.box:HighlightText() end
end

local function ClosePopup()
    popup:Hide()
    if not popup.importing then return end
    local text = popup.box:GetText()
    if not text:find("%S") then return end
    local count, last = Alerts.Import(text)
    RT.Print(TEXT_IMPORTED:format(count))
    if last then selected = last end
    Render()
end

local function BuildPopup()
    popup = CreateFrame("Frame", nil, page, "BackdropTemplate")
    popup:SetSize(POPUP_WIDTH, POPUP_HEIGHT)
    popup:SetPoint("CENTER")
    popup:SetFrameLevel(page:GetFrameLevel() + 40)
    popup:EnableMouse(true)
    Paint(popup, PANEL, AIR)
    popup.title = Label(popup, UI.TITLE_SIZE, INK)
    popup.title:SetPoint("TOPLEFT", PAD, -PAD)
    popup.help = Label(popup, UI.SMALL_SIZE + 1, MUTE)
    popup.help:SetPoint("TOPLEFT", popup.title, "BOTTOMLEFT", 0, -GAP)
    popup.help:SetWidth(POPUP_WIDTH - PAD * 2)
    local well = Well(popup, true)
    well:SetPoint("TOPLEFT", PAD, -(PAD + UI.TITLE_SIZE + UI.BODY_SIZE + GAP * 4))
    well:SetPoint("BOTTOMRIGHT", -PAD, PAD + UI.BUTTON_HEIGHT + GAP * 2)
    popup.box = UI.ScrollEdit("ForeverRaidToolsAlertPopupScroll", well)
    popup.box:SetWidth(POPUP_WIDTH - PAD * 2 - UI.SCROLL_BAR - 20)
    popup.go = Button(popup, TEXT_DONE, true, ClosePopup)
    popup.go:SetPoint("BOTTOMLEFT", PAD, PAD)
    popup.cancel = Button(popup, TEXT_CANCEL, false, function() popup:Hide() end)
    popup.cancel:SetPoint("LEFT", popup.go, "RIGHT", GAP, 0)
    popup:Hide()
end

local function BuildLeft()
    allPane = CreateFrame("Frame", nil, page)
    allPane:SetPoint("TOPLEFT")
    allPane:SetPoint("BOTTOMLEFT")
    allPane:SetWidth(PAD * 2 + LIST_WIDTH)
    local label = Label(allPane, UI.SMALL_SIZE, MUTE)
    label:SetPoint("TOPLEFT", PAD, -PAD)
    label:SetText(TEXT_SEARCH)
    local well = Well(allPane)
    well:SetPoint("TOPLEFT", PAD, -PAD - LABEL_HEIGHT)
    well:SetWidth(LIST_WIDTH)
    searchBox = well.box
    searchBox:SetScript("OnTextChanged", function() Render() end)

    local create = Button(allPane, TEXT_CREATE, true, function()
        Flush()
        selected = Alerts.Add(Alerts.New())
        Render()
    end)
    create:SetPoint("BOTTOMLEFT", PAD, PAD)
    local import = Button(allPane, TEXT_IMPORT, false, function()
        Flush()
        ShowPopup(true)
    end)
    import:SetPoint("LEFT", create, "RIGHT", GAP, 0)
    local export = Button(allPane, TEXT_EXPORT_ALL, false, function()
        Flush()
        ShowPopup(false, Alerts.Export(Alerts.List()))
    end)
    export:SetPoint("LEFT", import, "RIGHT", GAP, 0)

    listScroll = CreateFrame("ScrollFrame", "ForeverRaidToolsAlertListScroll", allPane, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", PAD, -PAD - LABEL_HEIGHT - UI.BUTTON_HEIGHT - GAP * 2)
    listScroll:SetPoint("BOTTOMLEFT", PAD, PAD + UI.BUTTON_HEIGHT + GAP * 2)
    listScroll:SetWidth(LIST_WIDTH - UI.SCROLL_BAR)
    listContent = CreateFrame("Frame", nil, listScroll)
    listContent:SetSize(LIST_WIDTH - UI.SCROLL_BAR, 1)
    listScroll:SetScrollChild(listContent)
end

local function Face(parent, size)
    local face = parent:CreateTexture(nil, "BORDER")
    face:SetSize(size, size)
    face:SetAlpha(FACE_ALPHA)
    face.fade = parent:CreateTexture(nil, "BORDER", nil, 1)
    face.fade:SetAllPoints(face)
    face.fade:SetColorTexture(1, 1, 1, 1)
    RT.Gradient(face.fade, { r = PANEL[1], g = PANEL[2], b = PANEL[3] }, { r = PANEL[1], g = PANEL[2], b = PANEL[3] }, 1, 0)
    return face
end

local function ShowFace(face, b)
    face:SetShown(b.model ~= nil)
    face.fade:SetShown(b.model ~= nil)
    if b.model then SetPortraitTextureFromCreatureDisplayID(face, b.model) end
end

local function Count(b)
    local n = 0
    for _, alert in ipairs(Alerts.List()) do
        if Alerts.IsFor(alert, b) then n = n + 1 end
    end
    return n
end

local function NewReminder(b, spellID)
    Flush()
    local alert = Alerts.New()
    alert.boss, alert.encounterID = b.name, b.encounter
    if spellID then
        alert.spellID = spellID
        alert.name = C_Spell.GetSpellName(spellID) or TEXT_ABILITY:format(spellID)
    end
    selected = Alerts.Add(alert)
    tab = "Trigger"
    Render()
end

local function Entry(i)
    local row = entries[i]
    if row then return row end
    row = CreateFrame("Button", nil, abilityContent, "BackdropTemplate")
    row:SetHeight(LIST_ROW)
    row:SetPoint("RIGHT")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_ICON, ROW_ICON)
    row.icon:SetPoint("LEFT", 8, 0)
    row.name = Label(row, UI.BODY_SIZE, INK)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
    row.name:SetPoint("RIGHT", -40, 0)
    row.name:SetJustifyV("MIDDLE")
    row.name:SetWordWrap(false)
    row.add = Button(row, TEXT_ADD_ONE, false, function(self) NewReminder(boss, self:GetParent().spellID) end)
    row.add.fixed = true
    row.add:SetWidth(UI.BUTTON_HEIGHT)
    row.add:SetPoint("RIGHT", -6, 0)
    row:SetScript("OnClick", function(self)
        if not self.alert then return end
        Flush()
        selected = self.alert
        Render()
    end)
    row:SetScript("OnEnter", function(self)
        if not self.spellID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(self.spellID)
        GameTooltip:AddLine(TEXT_ADD_HELP, MUTE[1], MUTE[2], MUTE[3])
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    entries[i] = row
    return row
end

local function AbilityRow(i, y, spellID)
    local row = Entry(i)
    row.spellID, row.alert = spellID, nil
    row:SetPoint("TOPLEFT", 0, -y)
    row.icon:Show()
    row.icon:SetTexture(spellID and C_Spell.GetSpellTexture(spellID) or nil)
    row.name:SetText(spellID and (C_Spell.GetSpellName(spellID) or TEXT_ABILITY:format(spellID)) or TEXT_OTHER)
    row.name:SetTextColor(unpack(spellID and INK or MUTE))
    row.add:SetShown(spellID ~= nil)
    Paint(row, PANEL, PANEL)
    row:Show()
end

local function ReminderRow(i, y, alert)
    local row = Entry(i)
    row.spellID, row.alert = nil, alert
    row:SetPoint("TOPLEFT", ROW_ICON + GAP * 2, -y)
    row.icon:Hide()
    row.name:SetText(alert.name .. "  " .. Alerts.TimesText(alert.times))
    row.name:SetTextColor(unpack(alert.enabled and INK or MUTE))
    row.add:Hide()
    local on = alert == selected
    Paint(row, on and RAISED or PANEL, on and AIR or PANEL)
    row:Show()
end

local function RenderAbilities()
    local mine, other = {}, {}
    local known = {}
    for _, id in ipairs(boss.abilities) do known[id] = true end
    for _, alert in ipairs(Alerts.List()) do
        if Alerts.IsFor(alert, boss) then
            if alert.spellID and known[alert.spellID] then
                mine[alert.spellID] = mine[alert.spellID] or {}
                table.insert(mine[alert.spellID], alert)
            else
                other[#other + 1] = alert
            end
        end
    end
    local i, y = 0, 0
    for _, id in ipairs(boss.abilities) do
        i = i + 1
        AbilityRow(i, y, id)
        y = y + LIST_ROW + 2
        for _, alert in ipairs(mine[id] or {}) do
            i = i + 1
            ReminderRow(i, y, alert)
            y = y + LIST_ROW + 2
        end
    end
    if #other > 0 then
        i = i + 1
        AbilityRow(i, y, nil)
        y = y + LIST_ROW + 2
        for _, alert in ipairs(other) do
            i = i + 1
            ReminderRow(i, y, alert)
            y = y + LIST_ROW + 2
        end
    end
    for k = i + 1, #entries do entries[k]:Hide() end
    abilityContent:SetHeight(math.max(1, y))
    abilityTitle:SetText(boss.name:upper())
    ShowFace(abilityFace, boss)
    local notes = {}
    if boss.encounter == 0 then notes[#notes + 1] = TEXT_NO_ENCOUNTER end
    if #boss.abilities == 0 then notes[#notes + 1] = TEXT_NO_ABILITIES end
    abilityNote:SetText(table.concat(notes, "\n"))
end

function RenderRaid()
    bossRows.view:SetShown(boss == nil)
    abilityView:SetShown(boss ~= nil)
    if boss then return RenderAbilities() end
    for i = 1, MAX_BOSSES do
        local row, b = bossRows[i], raid.bosses[i]
        row:SetShown(b ~= nil)
        if b then
            row.boss = b
            row.name:SetText(b.name)
            ShowFace(row.face, b)
            local n = Count(b)
            row.sub:SetText(n > 0 and TEXT_REMINDERS:format(n) or TEXT_NO_REMINDERS)
            Paint(row, PANEL, PANEL)
        end
    end
end

local function BuildRaidPane()
    raidPane = CreateFrame("Frame", nil, page)
    raidPane:SetPoint("TOPLEFT")
    raidPane:SetPoint("BOTTOMLEFT")
    raidPane:SetWidth(PAD * 2 + LIST_WIDTH)
    bossRows = { view = CreateFrame("Frame", nil, raidPane) }
    bossRows.view:SetAllPoints()
    for i = 1, MAX_BOSSES do
        local row = CreateFrame("Button", nil, bossRows.view, "BackdropTemplate")
        row:SetSize(LIST_WIDTH, LIST_ROW)
        row:SetPoint("TOPLEFT", PAD, -PAD - (i - 1) * (LIST_ROW + 2))
        row.name = Label(row, UI.BODY_SIZE, INK)
        row.name:SetPoint("TOPLEFT", 10, -5)
        row.name:SetWidth(LIST_WIDTH - 20)
        row.name:SetWordWrap(false)
        row.sub = Label(row, UI.SMALL_SIZE, MUTE)
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        row.face = Face(row, LIST_ROW - 2)
        row.face:SetPoint("RIGHT", -1, 0)
        row:SetScript("OnClick", function(self)
            Flush()
            boss = self.boss
            Render()
        end)
        bossRows[i] = row
    end

    abilityView = CreateFrame("Frame", nil, raidPane)
    abilityView:SetAllPoints()
    local back = Button(abilityView, TEXT_BACK, false, function()
        Flush()
        boss = nil
        Render()
    end)
    back:SetPoint("TOPLEFT", PAD, -PAD)
    abilityTitle = Label(abilityView, UI.BODY_SIZE, INK)
    abilityTitle:SetPoint("LEFT", back, "RIGHT", GAP * 2, 0)
    abilityTitle:SetPoint("RIGHT", -PAD, 0)
    abilityTitle:SetWordWrap(false)
    abilityFace = Face(abilityView, UI.BUTTON_HEIGHT + GAP)
    abilityFace:SetPoint("RIGHT", abilityView, "TOPLEFT", PAD + LIST_WIDTH, -PAD - UI.BUTTON_HEIGHT / 2)
    abilityNote = Label(abilityView, UI.SMALL_SIZE + 1, MUTE)
    abilityNote:SetPoint("TOPLEFT", back, "BOTTOMLEFT", 0, -GAP * 2)
    abilityNote:SetWidth(LIST_WIDTH)
    local general = Button(abilityView, TEXT_ADD_GENERAL, true, function() NewReminder(boss) end)
    general:SetPoint("BOTTOMLEFT", PAD, PAD)
    abilityScroll = CreateFrame("ScrollFrame", "ForeverRaidToolsAbilityScroll", abilityView, "UIPanelScrollFrameTemplate")
    abilityScroll:SetPoint("TOPLEFT", abilityNote, "BOTTOMLEFT", 0, -GAP * 2)
    abilityScroll:SetPoint("BOTTOMLEFT", PAD, PAD + UI.BUTTON_HEIGHT + GAP * 2)
    abilityScroll:SetWidth(LIST_WIDTH - UI.SCROLL_BAR)
    abilityContent = CreateFrame("Frame", nil, abilityScroll)
    abilityContent:SetSize(LIST_WIDTH - UI.SCROLL_BAR, 1)
    abilityScroll:SetScrollChild(abilityContent)
end

local function BuildHead()
    title = Label(right, UI.HEAD_SIZE, INK)
    title:SetPoint("TOPLEFT")
    sub = Label(right, UI.BODY_SIZE, MUTE)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)

    deleteButton = Button(right, TEXT_DELETE, false, function()
        Flush()
        local alert = selected
        UI.Confirm(TEXT_CONFIRM_DELETE:format(alert.name), function()
            Alerts.Remove(alert)
            if selected == alert then selected = not raid and Alerts.List()[1] or nil end
            Render()
        end)
    end)
    deleteButton:SetPoint("TOPRIGHT")
    local export = Button(right, TEXT_EXPORT, false, function()
        Flush()
        ShowPopup(false, Alerts.Line(selected))
    end)
    export:SetPoint("RIGHT", deleteButton, "LEFT", -GAP, 0)
    local duplicate = Button(right, TEXT_DUPLICATE, false, function()
        Flush()
        selected = Alerts.Duplicate(selected)
        Render()
    end)
    duplicate:SetPoint("RIGHT", export, "LEFT", -GAP, 0)
    local preview = Button(right, TEXT_PREVIEW, false, function()
        Flush()
        Display.Show(Alerts.Reminder(selected, selected.lead), math.max(1, selected.lead))
    end)
    preview:SetPoint("RIGHT", duplicate, "LEFT", -GAP, 0)
    local enabledLabel = Label(right, UI.BODY_SIZE, INK)
    enabledLabel:SetPoint("RIGHT", preview, "LEFT", -GAP * 2, 0)
    enabledLabel:SetText(TEXT_ENABLED)
    enabledToggle = UI.Toggle(right, function(value)
        Flush()
        selected.enabled = value
        Render()
    end)
    enabledToggle:SetPoint("RIGHT", enabledLabel, "LEFT", -GAP, 0)
    Bind(enabledToggle, function(alert) return alert.enabled end)
end

local function BuildFields()
    local fields = CreateFrame("Frame", nil, right)
    fields:SetPoint("TOPLEFT", 0, -HEAD_TOP)
    fields:SetSize(RIGHT_WIDTH, CELL_HEIGHT)
    TextCell(fields, 0, 0, 2, "ALERT NAME",
        function(alert) return alert.name end,
        function(alert, value) alert.name = value ~= "" and value or alert.name end)
    TextCell(fields, 2, 0, 1, "GROUP",
        function(alert) return alert.group end,
        function(alert, value) alert.group = value end)
    TextCell(fields, 3, 0, 1, "BOSS ID",
        function(alert) return alert.encounterID ~= 0 and alert.encounterID or "" end,
        function(alert, value) alert.encounterID = tonumber(value) or 0 end)

    local tabTop = HEAD_TOP + CELL_HEIGHT + GAP
    local previous
    for i = 1, #TABS do
        tabButtons[i] = Button(right, TABS[i], false, function()
            Flush()
            tab = TABS[i]
            Render()
        end)
        if previous then
            tabButtons[i]:SetPoint("LEFT", previous, "RIGHT", GAP, 0)
        else
            tabButtons[i]:SetPoint("TOPLEFT", 0, -tabTop)
        end
        previous = tabButtons[i]
        tabFrames[i] = CreateFrame("Frame", nil, right)
        tabFrames[i]:SetPoint("TOPLEFT", 0, -(tabTop + UI.BUTTON_HEIGHT + PAD))
        tabFrames[i]:SetPoint("BOTTOMRIGHT")
        build[TABS[i]](tabFrames[i])
    end
end

local function Build(parent)
    page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    BuildLeft()
    BuildRaidPane()
    empty = Label(page, UI.BODY_SIZE, MUTE)
    empty:SetPoint("TOPLEFT", PAD * 2 + LIST_WIDTH, -PAD)
    empty:SetText(TEXT_PICK)
    right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", PAD * 2 + LIST_WIDTH, -PAD)
    right:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    BuildHead()
    BuildFields()
    BuildPopup()
end

local function Tab(forRaid, lead)
    local holder
    return {
        lead = lead,
        Build = function(parent)
            holder = parent
            if not page then Build(parent) end
        end,
        Show = function()
            page:SetParent(holder)
            page:SetAllPoints()
            if raid ~= forRaid then
                raid, boss = forRaid, nil
                selected = not forRaid and Alerts.List()[1] or nil
            end
            Render()
        end,
        Hide = function()
            Flush()
            popup:Hide()
        end,
        Save = function() Flush() end,
    }
end

for _, r in ipairs(RT.RaidData) do
    RT.Window.AddPage("raids." .. r.key, r.name, Tab(r, LEAD_RAID))
end
RT.Window.AddPage("alerts", "All reminders", Tab(nil, LEAD))
