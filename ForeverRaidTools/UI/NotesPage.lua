-- NotesPage.lua: the Notes section, Shared Notes and Personal Notes: the notes on the left with a boss filter and the received note, the row-by-row builder or raw text on the right.
local _, RT = ...

local Notes, Store, Engine, Comms, Display, UI = RT.Notes, RT.Store, RT.Engine, RT.Comms, RT.Display, RT.UI

local Paint, Label, Button, Well, ScrollEdit, Dropdown = UI.Paint, UI.Label, UI.Button, UI.Well, UI.ScrollEdit, UI.Dropdown
local Clock, RaidColours = UI.Clock, UI.RaidColours
local STUDIO, PANEL, PANEL2, RAISED, RULE = UI.STUDIO, UI.PANEL, UI.PANEL2, UI.RAISED, UI.RULE
local INK, MUTE, LIVE_MUTE, AIR, BAD, GOOD = UI.INK, UI.MUTE, UI.LIVE_MUTE, UI.AIR, UI.BAD, UI.GOOD
local BAD_HEX, MUTE_HEX = "ffff4b4b", "ffa4a9b6"

local PAD, GAP = UI.PAD, UI.GAP

local LEAD_SHARED = "Notes for the whole raid. Load & Send gives the raid your note; everyone only sees the lines meant for them."
local LEAD_PERSONAL = "Notes only you see. They play alongside the raid note, and can load themselves for a boss and your spec."

local LIST_WIDTH = 260
local LIST_ROW_HEIGHT, LIST_ROWS = 40, 8
local BUTTON_HEIGHT, SCROLL_BAR = UI.BUTTON_HEIGHT, UI.SCROLL_BAR
local CONTENT_WIDTH = UI.PAGE_WIDTH - PAD * 3 - LIST_WIDTH - SCROLL_BAR
local ROW_HEIGHT, ROW_GAP = 44, 6
local ROW_BAR = 6
local COL_TIME, COL_PHASE, COL_WHO, COL_NAME = 16, 92, 128, 290
local WHO_WIDTH, KIND_WIDTH = 152, 70
local EDIT_PAD, EDIT_GAP, EDIT_COLUMNS = 12, 8, 4
local LABEL_HEIGHT = 16
local CELL_HEIGHT = LABEL_HEIGHT + BUTTON_HEIGHT
local CELL_WIDTH = (CONTENT_WIDTH - EDIT_PAD * 2 - EDIT_GAP * (EDIT_COLUMNS - 1)) / EDIT_COLUMNS
local EXTRA_WIDTH = (CONTENT_WIDTH - GAP * 2) / 2
local EXTRA_PAD = 12
local IMPORT_WIDTH, IMPORT_HEIGHT = 560, 380
local HEAD_SIZE, TITLE_SIZE, TIME_SIZE, NAME_SIZE, BODY_SIZE, SMALL_SIZE = 22, 16, 17, 14, 13, 11

local TEXT = {
    IMPORT = "Import",
    UNLOAD = "Unload",
    DELETE_ALL = "Delete all",
    CONFIRM_ALL = "Delete all your %s notes?",
    NEW = "New note",
    SAVE = "Save",
    DELETE = "Delete",
    CONFIRM_DELETE = "Delete the note \"%s\"?",
    LOAD_SEND = "Load & send",
    LOAD = "Load",
    BUILDER = "Builder",
    TEXT = "Text",
    ADD = "Add reminder",
    REMOVE = "Remove",
    CANCEL = "Cancel",
    LOADED = "LOADED",
    RECEIVED = "Received: %s from %s",
    NOT_RECEIVED = "Received: none",
    AGO_S = "  %ds ago",
    AGO_M = "  %dm ago",
    AGO_H = "  %dh ago",
    RECEIVED_NOTE = "note",
    UNLOAD_RECEIVED = "X",
    ALL_BOSSES = "All bosses",
    NO_BOSS = "No boss",
    FILTER_BOSS = "Boss %d",
    TIMELINE = "Timeline",
    AUTO = "AUTO-LOAD FOR SPEC",
    AUTO_OFF = "Off",
    AUTO_ALL = "All specs",
    NO_SETS = "No notes yet. Press New note or Import.",
    NO_ROWS = "No reminders in this note yet.",
    PICK = "Create a note or import one to start.",
    HELP_RAID = "The raid leader or an assistant sends a raid note. Everyone only sees the lines meant for them.",
    HELP_MINE = "Only you see these. Set Auto-load to load one by itself when its boss is pulled.",
    META = "%d reminders, %d for you",
    TO_FIX = "  |c" .. BAD_HEX .. "%d to fix|r",
    SAVED = "Saved.",
    LOADED_MSG = "\"%s\" loaded.",
    PULL = "Pull %s",
    SPELL = "Spell %s",
    NOBODY = "nobody",
    GROUP = "Group %s",
    NONE = "None.",
    BOSS = "BOSS ID",
    NAME = "NAME",
    ROW_BOSS = "BOSS %d",
    IMPORT_TITLE = "IMPORT NOTES",
    IMPORT_HELP = "Paste a note string. One string can hold several bosses; each becomes its own note.",
    TEXT_HELP = "One reminder per line, for example  time:50;tag:everyone;text:Spread;  A negative time fires before the pull.",
    INVITE = "%d players in raid-slot order.",
    FREE_HINT = "Any line that is not a reminder shows here.",
    CLEAR = "Clear",
    NO_COLOUR = "Display's own",
}

local SHOW_AS = { "", "Text", "Bar", "Icon", "Circle" }
local SHOW_AS_DEFAULT = "Default"
local SPEAK_OWN = "My own words"
local SPEAK = { "", "Yes", "No", SPEAK_OWN }
local SPEAK_VALUE = { [""] = "", Yes = "true", No = "false" }
local NO_COLOUR = { r = 1, g = 1, b = 1 }
local COLOUR_VALUE = "%.2f %.2f %.2f"
local CLEAR_GAP = 6

local function SpeakChoice(value)
    local lower = value:lower()
    if value == "" then return "" end
    if lower == "true" then return "Yes" end
    if lower == "false" then return "No" end
    return SPEAK_OWN
end

local function SpeakWords(value)
    return SpeakChoice(value) == SPEAK_OWN and value or ""
end

local function SpeakValue(choice)
    return SPEAK_VALUE[choice]
end

local function ColourOf(value)
    local r, g, b = value:match("^%s*([%d.]+)[%s:]+([%d.]+)[%s:]+([%d.]+)")
    r, g, b = tonumber(r), tonumber(g), tonumber(b)
    return r and g and b and { r = r, g = g, b = b } or nil
end
local TAG_WORDS = { everyone = "Everyone", healer = "Healers", tank = "Tanks", damager = "Damage", dps = "Damage",
    melee = "Melee", ranged = "Ranged" }
local FIELDS = {
    { key = "time", label = "TIME (SECONDS)" },
    { key = "ph", label = "PHASE" },
    { key = "tag", label = "WHO: NAME, HEALER, TANK, GROUP1, EVERYONE", span = 2 },
    { key = "spellid", label = "SPELL ID" },
    { key = "text", label = "TEXT: USE {CROSS} FOR MARKERS", span = 3 },
    { key = "DisplayType", label = "SHOW AS", choices = SHOW_AS },
    { key = "dur", label = "SHOW FOR (SECONDS)" },
    { key = "colors", label = "COLOUR", swatch = true },
    { key = "sound", label = "SOUND" },
    { key = "TTS", label = "SAY OUT LOUD", choices = SPEAK, read = SpeakChoice, write = SpeakValue },
    { key = "TTS", label = "WORDS TO SAY INSTEAD", span = 2, read = SpeakWords, words = true },
    { key = "TTSTimer", label = "SAY IT AT (SECONDS LEFT)" },
    { key = "countdown", label = "COUNT DOWN THE LAST (S)" },
    { key = "glowunit", label = "GLOW FRAMES OF", span = 2 },
}
local EXTRAS = { "READY-CHECK ASSIGNMENTS", "INTERRUPT ROTATION", "INVITE LIST", "RAID NOTE TEXT" }

local frame, listRows, listEmpty, received, receivedBox, helpText
local filter, importButton, deleteAllButton
local autoLabel, autoDrop, timelineButton
local right, emptyRight, title, meta, builderTab, textTab
local bossBox, nameBox
local scroll, content, rows, noRows, editor, addButton, extras
local textWell, textBox, textHelp
local sendButton, deleteButton
local importFrame, importBox
local kind, selected, draft = "shared", nil, ""
local bossFilter
local filterLabels, filterValues = {}, {}
local autoLabels, autoValues = {}, {}
local AGO_EVERY = 1
local sinceAgo = 0
local mode, openLine = TEXT.BUILDER, nil

local Render

local function Current()
    return selected and Store.Get(kind, selected)
end

local function Who(tag, colours, plain)
    local parts, first = {}, nil
    for token in (tag or ""):gmatch("%S+") do
        local lower = token:lower()
        local colour = colours[lower]
        first = first or colour
        local group = lower:match("^group([1-8])$")
        if TAG_WORDS[lower] then
            parts[#parts + 1] = TAG_WORDS[lower]
        elseif group then
            parts[#parts + 1] = TEXT.GROUP:format(group)
        elseif colour and not plain then
            parts[#parts + 1] = "|c" .. colour.colorStr .. token .. "|r"
        else
            parts[#parts + 1] = token
        end
    end
    if #parts == 0 then return TEXT.NOBODY, nil end
    return table.concat(parts, ", "), first
end

local function Caps(text)
    if text:find("|", 1, true) then return text end
    return (text:upper():gsub("%b{}", string.lower))
end

local function RowName(fields, plain)
    local text = fields.text and fields.text ~= "" and Display.Marked(Caps(fields.text)) or nil
    local spellID = tonumber(fields.spellid)
    if not spellID then return text or "" end
    local name = (C_Spell.GetSpellName(spellID) or TEXT.SPELL:format(spellID)):upper()
    if not text then return name end
    if plain then return name .. "  " .. text end
    return name .. "  |c" .. MUTE_HEX .. text .. "|r"
end

local function EachBox(fn)
    for i = 1, #editor.cells do
        if editor.cells[i].box then fn(editor.cells[i].box) end
    end
end

local function CommitHeader()
    if not Current() then return end
    local name = strtrim(nameBox:GetText())
    draft = Notes.SetHeader(draft, bossBox:GetText(), name)
end

local function CommitField(box)
    if not openLine then return false end
    local value = box:GetText()
    if value == box.shown then return false end
    box.shown = value
    draft = Notes.SetField(draft, openLine, box.key, value)
    return true
end

local function Flush()
    if not frame or not Current() then return end
    EachBox(function(box)
        CommitField(box)
        box:ClearFocus()
    end)
    bossBox:ClearFocus()
    nameBox:ClearFocus()
    textBox:ClearFocus()
    CommitHeader()
end

local function Save()
    local note = Current()
    if not note then return end
    Flush()
    local name = strtrim(nameBox:GetText())
    Store.Save(kind, note.id, name ~= "" and name or note.name, draft)
    return note
end

local function Select(id)
    Save()
    selected = id
    local note = Current()
    draft = note and note.text or ""
    openLine = nil
    if frame then
        nameBox:SetText(note and note.name or "")
        textBox:SetText(draft)
    end
    Render()
end

local function Reopen()
    local list = Store.List(kind)
    if not Current() then selected = Store.LoadedID(kind) or (list[1] and list[1].id) end
    local note = Current()
    draft = note and note.text or ""
    openLine = nil
    nameBox:SetText(note and note.name or "")
    textBox:SetText(draft)
    Render()
end

local function SetKind(value)
    Save()
    selected = nil
    kind = value
    local list = Store.List(kind)
    Select(Store.LoadedID(kind) or (list[1] and list[1].id))
end

local function SortKey(row)
    local r = row.reminder
    if not r then return 99, tonumber(row.fields.time) or 0 end
    return r.time < 0 and 0 or r.phase, r.time
end

local function ByTime(a, b)
    local pa, ta = SortKey(a)
    local pb, tb = SortKey(b)
    if pa ~= pb then return pa < pb end
    if ta ~= tb then return ta < tb end
    return a.line < b.line
end

local function NewRow()
    local row = CreateFrame("Button", nil, content)
    row:SetSize(CONTENT_WIDTH, ROW_HEIGHT)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetPoint("TOPLEFT")
    row.bar:SetPoint("BOTTOMLEFT")
    row.bar:SetWidth(ROW_BAR)
    row.time = Label(row, TIME_SIZE, INK)
    row.time:SetPoint("LEFT", COL_TIME, 0)
    row.phase = Label(row, SMALL_SIZE, MUTE)
    row.phase:SetPoint("LEFT", COL_PHASE, 0)
    row.who = Label(row, BODY_SIZE, INK)
    row.who:SetPoint("LEFT", COL_WHO, 0)
    row.who:SetWidth(WHO_WIDTH)
    row.who:SetWordWrap(false)
    row.name = Label(row, NAME_SIZE, INK)
    row.name:SetPoint("LEFT", COL_NAME, 0)
    row.name:SetPoint("RIGHT", -KIND_WIDTH, 0)
    row.name:SetWordWrap(false)
    row.kind = Label(row, SMALL_SIZE, MUTE)
    row.kind:SetPoint("RIGHT", -12, 0)
    row:SetScript("OnClick", function(self)
        Flush()
        openLine = openLine ~= self.line and self.line or nil
        Render()
    end)
    row:SetScript("OnEnter", function(self)
        if self.line ~= openLine then self.bg:SetColorTexture(RAISED[1], RAISED[2], RAISED[3]) end
    end)
    row:SetScript("OnLeave", function(self)
        if self.line ~= openLine then self.bg:SetColorTexture(PANEL2[1], PANEL2[2], PANEL2[3]) end
    end)
    return row
end

local function FillRow(row, data, colours)
    local open = data.line == openLine
    local fields, r = data.fields, data.reminder
    local who, colour = Who(fields.tag, colours, open)
    local ink, mute = open and STUDIO or INK, open and LIVE_MUTE or MUTE
    local bg = open and INK or PANEL2
    row.line = data.line
    row.bg:SetColorTexture(bg[1], bg[2], bg[3])
    if data.problem then
        row.bar:SetColorTexture(BAD[1], BAD[2], BAD[3])
    elseif colour then
        row.bar:SetColorTexture(colour.r, colour.g, colour.b)
    else
        row.bar:SetColorTexture(MUTE[1], MUTE[2], MUTE[3])
    end
    local time = tonumber(fields.time)
    row.time:SetText(not time and "--" or time < 0 and TEXT.PULL:format(fields.time) or Clock(time))
    row.time:SetTextColor(ink[1], ink[2], ink[3])
    row.phase:SetText(r and r.time >= 0 and "P" .. r.phase or "")
    row.phase:SetTextColor(mute[1], mute[2], mute[3])
    row.who:SetText(who)
    row.who:SetTextColor(ink[1], ink[2], ink[3])
    if data.problem then
        row.name:SetText(data.problem)
        row.name:SetTextColor(BAD[1], BAD[2], BAD[3])
    else
        row.name:SetText(RowName(fields, open))
        row.name:SetTextColor(ink[1], ink[2], ink[3])
    end
    local shown = r and (r.display or (r.spellID and RT.Settings().spellDisplay) or "Text") or ""
    row.kind:SetText(shown:upper())
    row.kind:SetTextColor(mute[1], mute[2], mute[3])
    row:Show()
end

local function FillEditor(fields)
    for i = 1, #editor.cells do
        local cell = editor.cells[i]
        local value = fields[cell.key] or ""
        if cell.read then value = cell.read(value) end
        if cell.swatch then
            local colour = ColourOf(value)
            cell.swatch:SetValue(colour or NO_COLOUR)
            cell.clear:SetShown(colour ~= nil)
            cell.none:SetShown(colour == nil)
        elseif cell.box then
            if not cell.box:HasFocus() then
                cell.box.shown = value
                cell.box:SetText(value)
            end
        else
            cell.dropdown:SetValue(value)
        end
    end
end

local function FillExtras(note)
    local body = {}
    local lines = {}
    for i = 1, #note.assigns do lines[i] = note.assigns[i].text .. " - " .. Who(note.assigns[i].tag, {}, true) end
    body[1] = #lines > 0 and table.concat(lines, "\n") or TEXT.NONE
    lines = {}
    for i = 1, #note.interrupts do lines[i] = i .. ". " .. table.concat(note.interrupts[i], " > ") end
    body[2] = #lines > 0 and table.concat(lines, "\n") or TEXT.NONE
    body[3] = note.invite and TEXT.INVITE:format(#note.invite) or TEXT.NONE
    body[4] = #note.lines > 0 and table.concat(note.lines, "\n") or TEXT.FREE_HINT
    for i = 1, #extras do
        extras[i].body:SetText(body[i])
        extras[i].height = EXTRA_PAD * 2 + TITLE_SIZE + GAP + extras[i].body:GetStringHeight()
    end
end

local function RenderRows(note)
    local sorted = {}
    for i = 1, #note.rows do sorted[i] = note.rows[i] end
    table.sort(sorted, ByTime)
    local colours = RaidColours()
    local y, opened = 0, false
    for i = 1, #sorted do
        local row = rows[i] or NewRow()
        rows[i] = row
        FillRow(row, sorted[i], colours)
        row:SetPoint("TOPLEFT", 0, -y)
        y = y + ROW_HEIGHT
        if sorted[i].line == openLine then
            opened = true
            editor:SetPoint("TOPLEFT", 0, -y)
            FillEditor(sorted[i].fields)
            y = y + editor:GetHeight()
        end
        y = y + ROW_GAP
    end
    for i = #sorted + 1, #rows do rows[i]:Hide() end
    editor:SetShown(opened)
    if not opened then openLine = nil end

    noRows:SetShown(#sorted == 0)
    if #sorted == 0 then y = y + BUTTON_HEIGHT end
    addButton:SetPoint("TOPLEFT", 0, -(y + GAP))
    y = y + GAP + BUTTON_HEIGHT + PAD

    FillExtras(note)
    for i = 1, #extras, 2 do
        local height = math.max(extras[i].height, extras[i + 1].height)
        extras[i]:SetPoint("TOPLEFT", 0, -y)
        extras[i + 1]:SetPoint("TOPLEFT", EXTRA_WIDTH + GAP * 2, -y)
        extras[i]:SetHeight(height)
        extras[i + 1]:SetHeight(height)
        y = y + height + GAP * 2
    end
    content:SetHeight(y)
end

local function Boss(note)
    local header = Notes.Parse(note.text).header
    return header and tonumber(header.EncounterID) or 0
end

local function Ago(at)
    local seconds = math.max(0, time() - at)
    if seconds < 60 then return TEXT.AGO_S:format(seconds) end
    if seconds < 3600 then return TEXT.AGO_M:format(math.floor(seconds / 60)) end
    return TEXT.AGO_H:format(math.floor(seconds / 3600))
end

local function RenderReceived()
    local got = kind == "shared" and Store.Received()
    if not got then
        received:SetText(TEXT.NOT_RECEIVED)
        return
    end
    local header = Notes.Parse(got.text).header
    received:SetText(TEXT.RECEIVED:format(header and header.Name or TEXT.RECEIVED_NOTE, got.sender)
        .. (got.at and Ago(got.at) or ""))
end

local function RenderFilter(list)
    local bosses, seen = {}, {}
    for _, note in ipairs(list) do
        local boss = Boss(note)
        if boss > 0 and not seen[boss] then
            seen[boss] = true
            bosses[#bosses + 1] = boss
        end
    end
    table.sort(bosses)
    wipe(filterLabels)
    wipe(filterValues)
    filterLabels[1], filterLabels[2] = TEXT.ALL_BOSSES, TEXT.NO_BOSS
    filterValues[TEXT.NO_BOSS] = 0
    local current = TEXT.ALL_BOSSES
    if bossFilter == 0 then current = TEXT.NO_BOSS end
    for _, boss in ipairs(bosses) do
        local label = TEXT.FILTER_BOSS:format(boss)
        filterLabels[#filterLabels + 1] = label
        filterValues[label] = boss
        if boss == bossFilter then current = label end
    end
    if current == TEXT.ALL_BOSSES then bossFilter = nil end
    filter:SetValue(current)
end

local function RenderList()
    local all = Store.List(kind)
    RenderFilter(all)
    local list = {}
    for _, note in ipairs(all) do
        if bossFilter == nil or Boss(note) == bossFilter then list[#list + 1] = note end
    end
    local loaded = Store.LoadedID(kind)
    for i = 1, LIST_ROWS do
        local row, note = listRows[i], list[i]
        row:SetShown(note ~= nil)
        if note then
            local boss = Boss(note)
            row.id = note.id
            row.name:SetText(note.name)
            row.sub:SetText(boss > 0 and TEXT.ROW_BOSS:format(boss) or "")
            row.tag:SetShown(note.id == loaded)
            local on = note.id == selected
            Paint(row, on and RAISED or PANEL, on and AIR or PANEL)
        end
    end
    listEmpty:SetShown(#list == 0)

    local shared = kind == "shared"
    local got = shared and Store.Received()
    receivedBox:SetShown(shared)
    importButton:ClearAllPoints()
    importButton:SetPoint("TOPLEFT", shared and receivedBox or filter, "BOTTOMLEFT", 0, -GAP * 2)
    RenderReceived()
    received:SetTextColor(unpack(got and GOOD or MUTE))
    receivedBox:SetBackdropBorderColor(unpack(got and GOOD or RULE))
    receivedBox.unload:SetShown(got ~= nil)
    helpText:SetText(shared and TEXT.HELP_RAID or TEXT.HELP_MINE)
    sendButton:SetLabel(shared and TEXT.LOAD_SEND or TEXT.LOAD)
end

function Render()
    if not frame or not frame:IsVisible() then return end
    RenderList()
    local note = Current()
    right:SetShown(note ~= nil)
    emptyRight:SetShown(note == nil)
    if not note then return end

    local parsed = Notes.Parse(draft)
    local me, mine = Engine.Me(), 0
    for i = 1, #parsed.reminders do
        if Notes.Matches(parsed.reminders[i].tag, me, RT.Settings().ignoreEveryone) then mine = mine + 1 end
    end
    title:SetText(note.name:upper())
    meta:SetText(TEXT.META:format(#parsed.reminders, mine)
        .. (#parsed.problems > 0 and TEXT.TO_FIX:format(#parsed.problems) or ""))

    local header = parsed.header or {}
    if not bossBox:HasFocus() then bossBox:SetText(header.EncounterID or "") end
    local personal = kind == "personal"
    autoLabel:SetShown(personal)
    autoDrop:SetShown(personal)
    if personal then
        local spec = Store.AutoLoad(note.id)
        local shown = TEXT.AUTO_OFF
        for label, value in pairs(autoValues) do
            if value == spec then shown = label end
        end
        autoDrop:SetValue(shown)
    end

    local building = mode == TEXT.BUILDER
    builderTab:SetPrimary(building)
    textTab:SetPrimary(not building)
    scroll:SetShown(building)
    textWell:SetShown(not building)
    textHelp:SetShown(not building)
    if building then
        RenderRows(parsed)
    elseif not textBox:HasFocus() then
        textBox:SetText(draft)
    end
end

local function SetMode(value)
    Flush()
    mode = value
    Render()
end

local function OnSave()
    if Save() then RT.Print(TEXT.SAVED) end
end

local function OnLoad()
    local note = Save()
    if not note then return end
    Store.Load(kind, note.id)
    if kind == "shared" and IsInRaid() then
        Comms.Send(note.text)
    else
        RT.Print(TEXT.LOADED_MSG:format(note.name))
    end
end

local function OnUnload()
    Store.Unload(kind)
    if kind == "shared" and IsInRaid() and RT.CanLead() then Comms.SendClear() end
end

local function OnDelete()
    local note = Current()
    if not note then return end
    local from = kind
    UI.Confirm(TEXT.CONFIRM_DELETE:format(note.name), function()
        if selected == note.id then selected = nil end
        Store.Delete(from, note.id)
        local list = Store.List(kind)
        if not selected then Select(list[1] and list[1].id) else Render() end
    end)
end

local function OnDeleteAll()
    local from = kind
    UI.Confirm(TEXT.CONFIRM_ALL:format(from == "shared" and "shared" or "personal"), function()
        Store.DeleteAll(from)
        if kind == from then
            selected = nil
            Select(nil)
        end
    end)
end

local function OnAdd()
    Flush()
    draft, openLine = Notes.AddReminder(draft)
    Render()
end

local function OnRemove()
    if not openLine then return end
    EachBox(function(box) box:ClearFocus() end)
    draft = Notes.RemoveLine(draft, openLine)
    openLine = nil
    Render()
end

local function OnReceived()
    local got = Store.Received()
    if not got then return end
    if got.copy and Store.Get("shared", got.copy) then return Select(got.copy) end
    local note = Store.Import("shared", got.text)
    if not note then return end
    got.copy = note.id
    Select(note.id)
end

local function BuildEditor()
    editor = CreateFrame("Frame", nil, content, "BackdropTemplate")
    Paint(editor, PANEL2, RULE)
    editor.cells = {}
    local column, line = 0, 0
    for i = 1, #FIELDS do
        local field = FIELDS[i]
        local span = field.span or 1
        if column + span > EDIT_COLUMNS then column, line = 0, line + 1 end
        local x = EDIT_PAD + column * (CELL_WIDTH + EDIT_GAP)
        local y = -(EDIT_PAD + line * (CELL_HEIGHT + EDIT_GAP))
        local width = CELL_WIDTH * span + EDIT_GAP * (span - 1)
        local label = Label(editor, SMALL_SIZE, MUTE)
        label:SetPoint("TOPLEFT", x, y)
        label:SetWidth(width)
        label:SetWordWrap(false)
        label:SetText(field.label)
        local cell = { key = field.key, index = i, read = field.read }
        if field.swatch then
            cell.swatch = UI.Swatch(editor, function(colour)
                local value = colour ~= NO_COLOUR and COLOUR_VALUE:format(colour.r, colour.g, colour.b) or ""
                draft = Notes.SetField(draft, openLine, field.key, value)
                Render()
            end)
            cell.swatch:SetPoint("TOPLEFT", x, y - LABEL_HEIGHT)
            cell.clear = Button(editor, TEXT.CLEAR, false, function()
                draft = Notes.SetField(draft, openLine, field.key, "")
                Render()
            end)
            cell.clear:SetPoint("LEFT", cell.swatch, "RIGHT", CLEAR_GAP, 0)
            cell.none = Label(editor, SMALL_SIZE + 1, MUTE)
            cell.none:SetPoint("LEFT", cell.swatch, "RIGHT", CLEAR_GAP, 0)
            cell.none:SetText(TEXT.NO_COLOUR)
        elseif field.choices then
            cell.dropdown = Dropdown(editor, field.choices, SHOW_AS_DEFAULT, function(value)
                EachBox(function(box) box:ClearFocus() end)
                if field.write then value = field.write(value) end
                if not value then return editor.words:SetFocus() end
                draft = Notes.SetField(draft, openLine, field.key, value)
                Render()
            end)
            cell.dropdown:SetPoint("TOPLEFT", x, y - LABEL_HEIGHT)
            cell.dropdown:SetWidth(width)
        else
            local well = Well(editor)
            well:SetPoint("TOPLEFT", x, y - LABEL_HEIGHT)
            well:SetWidth(width)
            cell.box = well.box
            cell.box.key = field.key
            cell.box:SetScript("OnEditFocusLost", function(self)
                if CommitField(self) then Render() end
            end)
            cell.box:SetScript("OnTabPressed", function(self)
                local nextCell = editor.cells[self.index % #editor.cells + 1]
                while not nextCell.box do nextCell = editor.cells[nextCell.index % #editor.cells + 1] end
                nextCell.box:SetFocus()
            end)
            cell.box.index = i
            if field.words then editor.words = cell.box end
        end
        editor.cells[i] = cell
        column = column + span
    end
    local remove = Button(editor, TEXT.REMOVE, false, OnRemove)
    remove:SetPoint("BOTTOMRIGHT", -EDIT_PAD, EDIT_PAD)
    editor:SetSize(CONTENT_WIDTH, EDIT_PAD * 2 + (line + 1) * CELL_HEIGHT + line * EDIT_GAP)
end

local function BuildImport()
    importFrame = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    importFrame:SetSize(IMPORT_WIDTH, IMPORT_HEIGHT)
    importFrame:SetPoint("CENTER")
    importFrame:SetFrameLevel(frame:GetFrameLevel() + 30)
    importFrame:EnableMouse(true)
    Paint(importFrame, PANEL, AIR)
    local heading = Label(importFrame, TITLE_SIZE, INK)
    heading:SetPoint("TOPLEFT", PAD, -PAD)
    heading:SetText(TEXT.IMPORT_TITLE)
    local help = Label(importFrame, SMALL_SIZE + 1, MUTE)
    help:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -GAP)
    help:SetWidth(IMPORT_WIDTH - PAD * 2)
    help:SetText(TEXT.IMPORT_HELP)
    local well = Well(importFrame, true)
    well:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -GAP * 2)
    well:SetPoint("BOTTOMRIGHT", -PAD, PAD + BUTTON_HEIGHT + GAP * 2)
    importBox = ScrollEdit("ForeverRaidToolsImportScroll", well)
    importBox:SetWidth(IMPORT_WIDTH - PAD * 2 - SCROLL_BAR - 20)
    local go = Button(importFrame, TEXT.IMPORT, true, function()
        local text = importBox:GetText()
        importFrame:Hide()
        if not text:find("%S") then return end
        local note = Store.Import(kind, text)
        if note then Select(note.id) end
    end)
    go:SetPoint("BOTTOMLEFT", PAD, PAD)
    local cancel = Button(importFrame, TEXT.CANCEL, false, function() importFrame:Hide() end)
    cancel:SetPoint("LEFT", go, "RIGHT", GAP, 0)
end

local function OnImport()
    if not importFrame then BuildImport() end
    importBox:SetText("")
    importFrame:Show()
    importBox:SetFocus()
end

local function BuildLeft(bodyTop)
    filter = Dropdown(frame, filterLabels, TEXT.ALL_BOSSES, function(value)
        bossFilter = filterValues[value]
        Render()
    end)
    filter:SetPoint("TOPLEFT", PAD, bodyTop)
    filter:SetWidth(LIST_WIDTH)

    receivedBox = CreateFrame("Button", nil, frame, "BackdropTemplate")
    receivedBox:SetScript("OnClick", OnReceived)
    receivedBox:SetPoint("TOPLEFT", filter, "BOTTOMLEFT", 0, -GAP * 2)
    receivedBox:SetSize(LIST_WIDTH, BUTTON_HEIGHT + GAP)
    Paint(receivedBox, PANEL2, RULE)
    receivedBox.unload = Button(receivedBox, TEXT.UNLOAD_RECEIVED, false, function() Store.Unload("shared") end)
    receivedBox.unload.fixed = true
    receivedBox.unload:SetWidth(BUTTON_HEIGHT - GAP)
    receivedBox.unload:SetHeight(BUTTON_HEIGHT - GAP)
    receivedBox.unload:SetPoint("RIGHT", -GAP / 2, 0)
    received = Label(receivedBox, SMALL_SIZE + 1, MUTE)
    received:SetPoint("LEFT", 10, 0)
    received:SetPoint("RIGHT", receivedBox.unload, "LEFT", -GAP, 0)
    received:SetJustifyV("MIDDLE")
    received:SetWordWrap(false)
    receivedBox:SetScript("OnUpdate", function(_, elapsed)
        sinceAgo = sinceAgo + elapsed
        if sinceAgo < AGO_EVERY then return end
        sinceAgo = 0
        RenderReceived()
    end)

    local import = Button(frame, TEXT.IMPORT, false, OnImport)
    importButton = import
    import:SetPoint("TOPLEFT", receivedBox, "BOTTOMLEFT", 0, -GAP * 2)
    local unload = Button(frame, TEXT.UNLOAD, false, OnUnload)
    unload:SetPoint("LEFT", import, "RIGHT", GAP, 0)
    deleteAllButton = Button(frame, TEXT.DELETE_ALL, false, OnDeleteAll)
    deleteAllButton:SetPoint("LEFT", unload, "RIGHT", GAP, 0)
    for _, b in ipairs({ import, unload, deleteAllButton }) do
        b.fixed = true
        b:SetWidth((LIST_WIDTH - GAP * 2) / 3)
    end

    listRows = {}
    for i = 1, LIST_ROWS do
        local row = CreateFrame("Button", nil, frame, "BackdropTemplate")
        row:SetSize(LIST_WIDTH, LIST_ROW_HEIGHT)
        row:SetPoint("TOPLEFT", import, "BOTTOMLEFT", 0, -GAP * 2 - (i - 1) * (LIST_ROW_HEIGHT + 2))
        row.name = Label(row, BODY_SIZE, INK)
        row.name:SetPoint("TOPLEFT", 10, -6)
        row.name:SetWidth(LIST_WIDTH - 86)
        row.name:SetWordWrap(false)
        row.sub = Label(row, SMALL_SIZE, MUTE)
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        row.tag = Label(row, SMALL_SIZE, AIR)
        row.tag:SetPoint("RIGHT", -10, 0)
        row.tag:SetText(TEXT.LOADED)
        row:SetScript("OnClick", function(self)
            Select(self.id)
        end)
        listRows[i] = row
    end
    listEmpty = Label(frame, SMALL_SIZE + 1, MUTE)
    listEmpty:SetPoint("TOPLEFT", listRows[1], "TOPLEFT", 0, -4)
    listEmpty:SetWidth(LIST_WIDTH)
    listEmpty:SetText(TEXT.NO_SETS)

    local new = Button(frame, TEXT.NEW, false, function() Select(Store.New(kind).id) end)
    new:SetPoint("BOTTOMLEFT", PAD, PAD)
    helpText = Label(frame, SMALL_SIZE + 1, MUTE)
    helpText:SetPoint("BOTTOMLEFT", new, "TOPLEFT", 0, GAP * 2)
    helpText:SetWidth(LIST_WIDTH)
end

local function BuildHead(bodyTop)
    local left = PAD * 2 + LIST_WIDTH
    emptyRight = Label(frame, BODY_SIZE, MUTE)
    emptyRight:SetPoint("TOPLEFT", left, bodyTop)
    emptyRight:SetText(TEXT.PICK)

    right = CreateFrame("Frame", nil, frame)
    right:SetPoint("TOPLEFT", left, bodyTop)
    right:SetPoint("BOTTOMRIGHT", -PAD, PAD)

    title = Label(right, HEAD_SIZE, INK)
    title:SetPoint("TOPLEFT")
    meta = Label(right, BODY_SIZE, MUTE)
    meta:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    textTab = Button(right, TEXT.TEXT, false, function() SetMode(TEXT.TEXT) end)
    textTab:SetPoint("TOPRIGHT")
    builderTab = Button(right, TEXT.BUILDER, false, function() SetMode(TEXT.BUILDER) end)
    builderTab:SetPoint("RIGHT", textTab, "LEFT", -GAP, 0)
    timelineButton = Button(right, TEXT.TIMELINE, false, function()
        if Save() then RT.Timeline.Show(kind, selected) end
    end)
    timelineButton:SetPoint("RIGHT", builderTab, "LEFT", -GAP * 3, 0)

    local headTop = -(HEAD_SIZE + BODY_SIZE + GAP * 4)
    local bossLabel = Label(right, SMALL_SIZE, MUTE)
    bossLabel:SetPoint("TOPLEFT", 0, headTop)
    bossLabel:SetText(TEXT.BOSS)
    local bossWell = Well(right)
    bossWell:SetPoint("TOPLEFT", bossLabel, "BOTTOMLEFT", 0, -4)
    bossWell:SetWidth(CELL_WIDTH)
    bossBox = bossWell.box
    bossBox:SetScript("OnEditFocusLost", function()
        CommitHeader()
        Render()
    end)

    local nameLabel = Label(right, SMALL_SIZE, MUTE)
    nameLabel:SetPoint("TOPLEFT", bossLabel, "TOPLEFT", CELL_WIDTH + EDIT_GAP, 0)
    nameLabel:SetText(TEXT.NAME)
    local nameWell = Well(right)
    nameWell:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 0, -4)
    nameWell:SetWidth(CELL_WIDTH * 2 + EDIT_GAP)
    nameBox = nameWell.box

    autoLabel = Label(right, SMALL_SIZE, MUTE)
    autoLabel:SetPoint("TOPLEFT", bossLabel, "TOPLEFT", (CELL_WIDTH + EDIT_GAP) * 3, 0)
    autoLabel:SetText(TEXT.AUTO)
    autoLabels[1], autoLabels[2] = TEXT.AUTO_OFF, TEXT.AUTO_ALL
    autoValues[TEXT.AUTO_ALL] = Store.ALL_SPECS
    local _, _, classID = UnitClass("player")
    for i = 1, C_SpecializationInfo.GetNumSpecializationsForClassID(classID) do
        local id, name = C_SpecializationInfo.GetSpecializationInfo(i)
        if id and name then
            autoLabels[#autoLabels + 1] = name
            autoValues[name] = id
        end
    end
    autoDrop = Dropdown(right, autoLabels, nil, function(value)
        if selected then Store.SetAutoLoad(selected, autoValues[value]) end
    end)
    autoDrop:SetPoint("TOPLEFT", autoLabel, "BOTTOMLEFT", 0, -4)
    autoDrop:SetWidth(CELL_WIDTH)
    return headTop - LABEL_HEIGHT - BUTTON_HEIGHT - PAD
end

local function BuildBuilder(bodyOffset, footer)
    scroll = CreateFrame("ScrollFrame", "ForeverRaidToolsRowScroll", right, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, bodyOffset)
    scroll:SetPoint("BOTTOMRIGHT", -SCROLL_BAR, footer)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(CONTENT_WIDTH, 1)
    scroll:SetScrollChild(content)
    rows = {}
    noRows = Label(content, BODY_SIZE, MUTE)
    noRows:SetPoint("TOPLEFT", 0, -4)
    noRows:SetText(TEXT.NO_ROWS)
    BuildEditor()
    addButton = Button(content, TEXT.ADD, false, OnAdd)
    extras = {}
    for i = 1, #EXTRAS do
        local panel = CreateFrame("Frame", nil, content, "BackdropTemplate")
        panel:SetWidth(EXTRA_WIDTH)
        Paint(panel, PANEL2, RULE)
        local heading = Label(panel, SMALL_SIZE + 1, INK)
        heading:SetPoint("TOPLEFT", EXTRA_PAD, -EXTRA_PAD)
        heading:SetText(EXTRAS[i])
        panel.body = Label(panel, SMALL_SIZE + 1, MUTE)
        panel.body:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -GAP)
        panel.body:SetWidth(EXTRA_WIDTH - EXTRA_PAD * 2)
        extras[i] = panel
    end
end

local function BuildTextMode(bodyOffset, footer)
    textWell = Well(right, true)
    textWell:SetPoint("TOPLEFT", 0, bodyOffset)
    textWell:SetPoint("BOTTOMRIGHT", 0, footer + SMALL_SIZE * 2 + GAP * 2)
    textBox = ScrollEdit("ForeverRaidToolsEditScroll", textWell)
    textBox:SetWidth(CONTENT_WIDTH - 20)
    textBox:SetScript("OnTextChanged", function(self, user)
        if user then draft = self:GetText() end
    end)
    textBox:SetScript("OnEditFocusLost", function() Render() end)
    textHelp = Label(right, SMALL_SIZE + 1, MUTE)
    textHelp:SetPoint("TOPLEFT", textWell, "BOTTOMLEFT", 0, -GAP)
    textHelp:SetPoint("RIGHT")
    textHelp:SetText(TEXT.TEXT_HELP)

    sendButton = Button(right, TEXT.LOAD_SEND, true, OnLoad)
    sendButton:SetPoint("BOTTOMLEFT")
    local save = Button(right, TEXT.SAVE, false, OnSave)
    save:SetPoint("LEFT", sendButton, "RIGHT", GAP, 0)
    deleteButton = Button(right, TEXT.DELETE, false, OnDelete)
    deleteButton:SetPoint("BOTTOMRIGHT")
end

local function Build(parent)
    frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    local bodyOffset, footer = BuildHead(-PAD), BUTTON_HEIGHT + PAD
    BuildBuilder(bodyOffset, footer)
    BuildTextMode(bodyOffset, footer)
    BuildLeft(-PAD)
end

local function Tab(pageKind, lead)
    local holder
    return {
        lead = lead,
        Build = function(parent)
            holder = parent
            if not frame then Build(parent) end
        end,
        Show = function()
            frame:SetParent(holder)
            frame:SetAllPoints()
            if kind ~= pageKind then SetKind(pageKind) else Reopen() end
        end,
        Hide = function() Save() end,
        Save = function() Save() end,
    }
end

RT.Window.AddPage("notes.shared", "Shared Notes", Tab("shared", LEAD_SHARED))
RT.Window.AddPage("notes.personal", "Personal Notes", Tab("personal", LEAD_PERSONAL))

RT.Listen("NotesChanged", function() Render() end)
