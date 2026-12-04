-- AlertsPage.lua: the Raids section: each raid's bosses and their abilities to make reminders for, the list of every boss reminder, and the editor for the selected one.
local _, RT = ...

local Alerts, Display, UI = RT.Alerts, RT.Display, RT.UI
local Paint, Label, Button, Well = UI.Paint, UI.Label, UI.Button, UI.Well
local PANEL, RAISED, INK, MUTE, AIR, STUDIO, BLACK = UI.PANEL, UI.RAISED, UI.INK, UI.MUTE, UI.AIR, UI.STUDIO, UI.BLACK
local PAD, GAP = UI.PAD, UI.GAP

local LIST_WIDTH = 260
local RIGHT_WIDTH = UI.PAGE_WIDTH - PAD * 3 - LIST_WIDTH
local COLUMNS = 4
local CELL_WIDTH = (RIGHT_WIDTH - GAP * (COLUMNS - 1)) / COLUMNS
local LABEL_HEIGHT = 16
local CELL_HEIGHT = LABEL_HEIGHT + UI.BUTTON_HEIGHT + GAP * 2
local LIST_ROW, LIST_HEAD, GROUP_HEAD = 38, 24, 30
-- Rows sit in from the scroll lists' edges, which would otherwise clip the outer half of their bevelled border.
local CARD_INSET = 4
local TIMES_WIDTH, TIMES_ROWS = 340, 5
local HEAD_TOP = UI.HEAD_SIZE + UI.BODY_SIZE + GAP * 4
local PREVIEW_HEIGHT = 90
local POPUP_WIDTH, POPUP_HEIGHT = 600, 380
local CLASS_IDS = 13
local MAX_PHASES = 4
local LOAD_COLUMNS = 5
local LOAD_WIDTH = (RIGHT_WIDTH - GAP * (LOAD_COLUMNS - 1)) / LOAD_COLUMNS
local TOGGLE_STEP = 24
local CHECK_X = 8

local LEAD = "Every reminder you have, from every raid. Make custom reminders here with Create, and share them with Import and Export."
local LEAD_RAID = "Pick a boss, then press + beside an ability to make a reminder for it. Reminders take the ability's cast times from the boss timeline; set your own times on All reminders."
local LEAD_ONE_BOSS = "Press + beside an ability to make a reminder for it. Reminders take the ability's cast times from the boss timeline; set your own times on All reminders."
local MAX_BOSSES = 16
-- Boss cards: three to a row, tall enough for the last row to reach the page's bottom (up to maxH), a short last
-- row centred, and the journal portrait at its own 128 x 64.
local GRID = { cols = 3, portrait = 64, minH = 66, maxH = 120, gap = 12, top = 34, nameSize = 15, shade = 0.4, hover = 0.08 }
local CARD_WIDTH = (UI.PAGE_WIDTH - PAD * 2 - GRID.gap * (GRID.cols - 1)) / GRID.cols
local ROW_ICON = 22
-- The Dungeon Journal's boss portraits, 2:1, by encounter; Forever's own bosses have none.
local PORTRAITS = { [1084] = 1379025 }
-- The creature sits in the left of its portrait; this crop zooms in on it at the same 2:1 shape.
local PORTRAIT_CROP = { 0, 0.7, 0.15, 0.85 }
-- A boss's title box over its abilities shows this strip of its banner (10:1, the box's shape) where it has one.
local BANNERS = { [1084] = { file = "Interface\\AddOns\\ForeverRaidTools\\Media\\onyxia_banner",
    crop = { 0.12, 0.92, 0.40, 0.72 } } }
local TEXT_INSET = 9
local TEXT_BACK = "< Bosses"
local TEXT_REMINDERS = "%d reminders"
local TEXT_NO_REMINDERS = "No reminders"
local TEXT_NO_ENCOUNTER = "Encounter ID not known yet: reminders made here fire once an update has it."
local TEXT_NO_ABILITIES = "No abilities known for this boss yet. Make a custom reminder on All reminders."
local TEXT_ADD = { one = "+", general = "+ Reminder" }
local TEXT_ABILITY = "Spell %d"
local TEXT_TEST_PULL, TEXT_TEST_STOP = "Test pull", "Stop test"
local TEXT_AURAS = "Auras"
local TEXT_TEST_NOTHING = "Nothing to test for this boss: it has no abilities or reminders yet."
local TEXT_ADD_HELP = "Click to make or edit this ability's reminder. + adds another reminder for it. Right-click a reminder for more."
-- The right-click menu's labels, and what Copy takes from each editor tab; a reminder's name, text and spell stay its own.
local MENU = {
    text = { check = "Raid version check", duplicate = "Duplicate", copy = "Copy %s", paste = "Paste %s",
        ungroup = "Remove from group", delete = "Delete" },
    order = { "Display", "Trigger", "Sound", "Load" },
    Display = { "type", "lead", "sticky", "hideTimer", "hideSwipe", "ticks", "taunt", "glow", "colour", "ink", "glowColour" },
    Trigger = { "phases", "times", "ownTimes", "phaseTimes" },
    Sound = { "tts", "say", "ttsTimer", "countdown", "sound" },
    Load = { "roles", "classes", "specs", "names" },
}
local TEXT_MENU = MENU.text
local TEXT_GROUP_HELP = "Tick to turn the whole group on or off."
local TEXT_PICK = "No boss reminders yet. Press Create to make one for a boss."
local TEXT_PICK_RAID = "Pick a boss to see its abilities."
local TEXT_PICK_ABILITY = "Click one of its abilities to make a reminder for it."
local TEXT_SEARCH = "SEARCH"
local TEXT_CREATE, TEXT_IMPORT, TEXT_EXPORT_ALL = "Create", "Import", "Export all"
local TEXT_PREVIEW = "Preview"
local TEXT_DELETE = "Delete"
local TEXT_CONFIRM_DELETE = "Delete the reminder \"%s\"?"
local TEXT_ENABLED = "Enabled"
local TEXT_BOSS = "Boss %s"
local TEXT_NO_BOSS = "No boss yet"
local TEXT_OFF = "off"
local TEXT_SUB = "%s  -  %s"
-- The import and export popup's text; kept in one table because this file is near Lua's 200-local limit.
local POPUP_TEXT = {
    done = "Done", cancel = "Cancel",
    importTitle = "IMPORT BOSS REMINDERS", exportTitle = "EXPORT BOSS REMINDERS",
    importHelp = "Paste boss reminder lines from another player. They are added next to the ones you already have.",
    exportHelp = "Copy this text with Ctrl+C and share it.",
    imported = "%d boss reminders imported.",
}
local TEXT_PREVIEW_LABEL = "PREVIEW"
local TEXT_PHASE, TEXT_PHASE_TIMES = "Phase %d", "PHASE %d TIMES: SECONDS INTO THE PHASE"
local TEXT_TIMES = "TRIGGER TIMES: SECONDS INTO THE PHASE"
local TEXT_TRIGGER_HELP = "Times count from the start of each phase. Phase 2 and later start at the phase flags placed on the Timeline (Notes > Timeline); a phase with no flag does not fire."
local TEXT_SOUND_HELP = "A sound plays instead of the spoken words, at the same moment."
local TEXT_LOAD_HELP = "Leave a row unticked or empty and it does not limit who sees the reminder."
local TEXT_SPECS_HELP = "Tick a class to pick its specs."
local TEXT_NO_SOUND, TEXT_PLAY = "None", "Play"
local TEXT_MORE = "More options"
local TEXT_BASICS_HELP = { raid = "More options has phases, colours, bar ticks, raid frame glows and who it loads for.",
    all = "Times count from the pull. More options has phases, colours, bar ticks, raid frame glows and who it loads for." }
local TABS = { "Basics", "Display", "Trigger", "Sound", "Load" }
local TYPES = { "Text", "Bar", "Icon", "Circle" }
local ROLES = { { "tank", "Tank" }, { "healer", "Healer" }, { "dps", "DPS" }, { "melee", "Melee" }, { "ranged", "Ranged" } }
local DEFAULT_COLOUR = { r = 1, g = 0.784, b = 0.239 }
local DEFAULT_INK = { r = 0.961, g = 0.965, b = 0.973 }
local DEFAULT_GLOW = { r = 0.078, g = 0.961, b = 0.341 }

local page, right, empty, title, sub, searchBox, previewStrip
local allPane, raidPane, bossRows, abilityView, abilityTitle, abilityNote, abilityScroll, abilityContent, abilityBanner
local entries, groupHeads = {}, {}
local raid, boss
local listScroll, listContent, listRows, listHeads = nil, nil, {}, {}
local enabledToggle, deleteButton
local tabButtons, tabFrames = {}, {}
local controls = {}
local timesPhase
local more = false
local loadFrame, specTop, specChecks, specNote, namesCell = nil, 0, {}, nil, nil
local popup, aurasPane, aurasButton
local selected, tab = nil, TABS[1]
local menuState = {}
local aurasOpen = false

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

local function Check(parent, x, y, width, text, onChange)
    local toggle = UI.Toggle(parent, onChange)
    toggle:SetPoint("TOPLEFT", x, y)
    toggle.label = Label(parent, UI.BODY_SIZE, INK)
    toggle.label:SetPoint("LEFT", toggle, "RIGHT", GAP + 2, 0)
    toggle.label:SetWidth(width - 30)
    toggle.label:SetWordWrap(false)
    toggle.label:SetText(text)
    return toggle
end

local function CheckAt(parent, x, y, width, text, get, set)
    return Bind(Check(parent, x, y, width, text, function(value)
        if selected then
            Flush()
            set(selected, value)
            Changed()
        end
    end), get)
end

local function ToggleCell(parent, column, line, span, text, get, set)
    return CheckAt(parent, column * (CELL_WIDTH + GAP), -line * CELL_HEIGHT - LABEL_HEIGHT - 5,
        CELL_WIDTH * span, text, get, set)
end

local function SwatchCell(parent, column, line, text, key, fallback)
    local x, y = Cell(parent, column, line, 1, text)
    local swatch = UI.Swatch(parent, function(value)
        selected[key] = value
        Changed()
    end)
    swatch:SetPoint("TOPLEFT", x, y)
    return Bind(swatch, function(alert) return alert[key] or fallback end)
end

local function OwnColour(parent, column, line, text, key, fallback)
    ToggleCell(parent, column, line, 1, text,
        function(alert) return alert[key] ~= nil end,
        function(alert, value) alert[key] = value and (alert[key] or fallback) or nil end)
    SwatchCell(parent, column + 1, line, "COLOUR", key, fallback)
end

local function Heading(parent, y, text)
    local label = Label(parent, UI.SMALL_SIZE, MUTE)
    label:SetPoint("TOPLEFT", 0, y)
    label:SetText(text)
    return label
end

local function Help(parent, line, text)
    local label = Label(parent, UI.SMALL_SIZE + 1, MUTE)
    label:SetPoint("TOPLEFT", 0, -line * CELL_HEIGHT)
    label:SetWidth(RIGHT_WIDTH)
    label:SetText(text)
    return label
end

local function HasPhase(alert, phase)
    for _, p in ipairs(alert.phases) do
        if p == phase then return true end
    end
    return false
end

local function SetPhase(alert, phase, on)
    local phases = {}
    for _, p in ipairs(alert.phases) do
        if p ~= phase then phases[#phases + 1] = p end
    end
    if on then phases[#phases + 1] = phase end
    if #phases == 0 then return end
    table.sort(phases)
    alert.phases = phases
end

local build = {}
-- Pieces the Basics tab shares with the full tabs. Trigger times are edited on All reminders only.
local part = {}

function build.Display(parent)
    part.ShowAs(parent)
    TextCell(parent, 0, 1, 3, "TEXT: USE {SKULL} OR {CROSS} FOR MARKERS",
        function(alert) return alert.text end,
        function(alert, value) alert.text = value end)
    TextCell(parent, 3, 1, 1, "SPELL ID: ITS ICON AND NAME",
        function(alert) return alert.spellID end,
        function(alert, value) alert.spellID = tonumber(value) end)
    NumberCell(parent, 0, 2, "SHOW THIS EARLY (S)", "lead", 8)
    NumberCell(parent, 1, 2, "STAY UP AFTER (S)", "sticky", 0)
    ToggleCell(parent, 2, 2, 1, "Hide the timer",
        function(alert) return alert.hideTimer end,
        function(alert, value) alert.hideTimer = value end)
    ToggleCell(parent, 3, 2, 1, "Hide the swipe (icons)",
        function(alert) return alert.hideSwipe end,
        function(alert, value) alert.hideSwipe = value end)
    OwnColour(parent, 0, 3, "Own colour", "colour", DEFAULT_COLOUR)
    OwnColour(parent, 2, 3, "Own text colour", "ink", DEFAULT_INK)
    TextCell(parent, 0, 4, 1, "BAR TICKS (S LEFT)",
        function(alert) return Alerts.TimesText(alert.ticks) end,
        function(alert, value) alert.ticks = Alerts.Times(value) end)
    TextCell(parent, 1, 4, 1, "ICON IN THE LIST (SPELL ID)",
        function(alert) return alert.listIcon end,
        function(alert, value) alert.listIcon = tonumber(value) end)
    ToggleCell(parent, 2, 4, 2, "Use my class's taunt as the spell",
        function(alert) return alert.taunt end,
        function(alert, value) alert.taunt = value end)
    TextCell(parent, 0, 5, 2, "GLOW THESE PLAYERS' RAID FRAMES (NAMES OR NICKNAMES)",
        function(alert) return alert.glow end,
        function(alert, value) alert.glow = value end)
    OwnColour(parent, 2, 5, "Own glow colour", "glowColour", DEFAULT_GLOW)
end

function part.ShowAs(parent)
    local _, y = Cell(parent, 0, 0, 4, "SHOW AS")
    local tiles = {}
    for i, value in ipairs(TYPES) do
        local tile = Button(parent, value, false, function()
            Flush()
            selected.type = value
            Changed()
        end)
        tile.fixed = true
        tile:SetWidth(CELL_WIDTH)
        tile:SetPoint("TOPLEFT", (i - 1) * (CELL_WIDTH + GAP), y)
        tiles[value] = tile
    end
    Bind({ SetValue = function(_, current)
        for value, tile in pairs(tiles) do tile:SetPrimary(value == current) end
    end }, function(alert) return alert.type end)
end

function part.Times(parent, y)
    local heading = Heading(parent, y, TEXT_TIMES)
    local list = UI.TimesList(parent, TIMES_WIDTH, TIMES_ROWS)
    list:SetPoint("TOPLEFT", 0, y - LABEL_HEIGHT - GAP - UI.BUTTON_HEIGHT)
    local phaseButtons = {}
    for p = 1, MAX_PHASES do
        phaseButtons[p] = Button(parent, TEXT_PHASE:format(p), false, function()
            timesPhase = p
            Changed()
        end)
    end
    Bind({ SetValue = function(_, alert)
        if not HasPhase(alert, timesPhase or 0) then timesPhase = alert.phases[1] end
        heading:SetShown(raid == nil)
        list:SetShown(raid == nil)
        local x = 0
        for p = 1, MAX_PHASES do
            local button = phaseButtons[p]
            local shown = raid == nil and alert.ownTimes and HasPhase(alert, p)
            button:SetShown(shown)
            if shown then
                button:SetPoint("TOPLEFT", x, y - LABEL_HEIGHT)
                button:SetPrimary(p == timesPhase)
                x = x + button:GetWidth() + GAP
            end
        end
        heading:SetText(alert.ownTimes and TEXT_PHASE_TIMES:format(timesPhase) or TEXT_TIMES)
        local phase = timesPhase
        local times = alert.ownTimes and (alert.phaseTimes[phase] or {}) or alert.times
        list:Edit(times, function(new)
            if alert.ownTimes then alert.phaseTimes[phase] = new else alert.times = new end
            Changed()
        end)
    end }, function(alert) return alert end)
    return list
end

function part.Sound(parent, x, y, width)
    local sounds = { TEXT_NO_SOUND }
    for _, name in ipairs(RT.AuraSounds.SOUNDS) do sounds[#sounds + 1] = name end
    local dropdown = UI.Dropdown(parent, sounds, nil, function(value)
        selected.sound = value == TEXT_NO_SOUND and "" or value
        Changed()
    end)
    dropdown:SetPoint("TOPLEFT", x, y)
    dropdown:SetWidth(width)
    Bind(dropdown, function(alert) return alert.sound ~= "" and alert.sound or TEXT_NO_SOUND end)
    local play = Button(parent, TEXT_PLAY, false, function()
        if selected.sound ~= "" then Display.PlaySound(selected.sound) end
    end)
    play:SetPoint("LEFT", dropdown, "RIGHT", GAP, 0)
    return dropdown
end

function build.Basics(parent)
    part.ShowAs(parent)
    TextCell(parent, 0, 1, 3, "TEXT: BLANK SHOWS THE ABILITY'S NAME",
        function(alert) return alert.text end,
        function(alert, value) alert.text = value end)
    NumberCell(parent, 3, 1, "SHOW THIS EARLY (S)", "lead", 8)
    part.Times(parent, -2 * CELL_HEIGHT)
    local x = TIMES_WIDTH + GAP * 3
    local listTop = -2 * CELL_HEIGHT - LABEL_HEIGHT - GAP - UI.BUTTON_HEIGHT
    local width = RIGHT_WIDTH - x - GAP - 60
    local side = CreateFrame("Frame", nil, parent)
    side:SetSize(RIGHT_WIDTH - x, 1)
    local label = Label(side, UI.SMALL_SIZE, MUTE)
    label:SetPoint("TOPLEFT")
    label:SetText("SOUND")
    CheckAt(side, 0, -LABEL_HEIGHT, width, "Speak it",
        function(alert) return alert.tts end,
        function(alert, value) alert.tts = value end)
    part.Sound(side, 0, -LABEL_HEIGHT - UI.BUTTON_HEIGHT - GAP, width)
    local help = Label(side, UI.SMALL_SIZE + 1, MUTE)
    help:SetPoint("TOPLEFT", 0, -LABEL_HEIGHT - (UI.BUTTON_HEIGHT + GAP) * 2 - GAP)
    help:SetWidth(RIGHT_WIDTH - x)
    Bind({ SetValue = function()
        side:ClearAllPoints()
        side:SetPoint("TOPLEFT", raid and 0 or x, raid and -2 * CELL_HEIGHT or listTop)
        help:SetText(raid and TEXT_BASICS_HELP.raid or TEXT_BASICS_HELP.all)
    end }, function() end)
end

function build.Trigger(parent)
    Heading(parent, 0, "FIRES IN")
    for p = 1, MAX_PHASES do
        ToggleCell(parent, p - 1, 0, 1, TEXT_PHASE:format(p),
            function(alert) return HasPhase(alert, p) end,
            function(alert, value) SetPhase(alert, p, value) end)
    end
    local own = ToggleCell(parent, 0, 1, 2, "Different times in each phase",
        function(alert) return alert.ownTimes end,
        function(alert, value) alert.ownTimes = value end)
    local list = part.Times(parent, -2 * CELL_HEIGHT)
    local help = Help(parent, 0, TEXT_TRIGGER_HELP)
    Bind({ SetValue = function()
        own:SetShown(raid == nil)
        own.label:SetShown(raid == nil)
        help:ClearAllPoints()
        if raid then
            help:SetPoint("TOPLEFT", 0, -CELL_HEIGHT)
            help:SetWidth(RIGHT_WIDTH)
        else
            help:SetPoint("TOPLEFT", list, "TOPRIGHT", GAP * 3, 0)
            help:SetWidth(RIGHT_WIDTH - TIMES_WIDTH - GAP * 3)
        end
    end }, function() end)
end

function build.Sound(parent)
    ToggleCell(parent, 0, 0, 1, "Speak it",
        function(alert) return alert.tts end,
        function(alert, value) alert.tts = value end)
    TextCell(parent, 1, 0, 3, "WORDS TO SPEAK: BLANK SPEAKS THE DISPLAY TEXT",
        function(alert) return alert.say end,
        function(alert, value) alert.say = value end)
    NumberCell(parent, 0, 1, "SPEAK AT (S LEFT)", "ttsTimer", 5)
    NumberCell(parent, 1, 1, "COUNT DOWN THE LAST (S)", "countdown", 0)
    local x, y, width = Cell(parent, 2, 1, 1, "OR PLAY A SOUND")
    part.Sound(parent, x, y, width)
    Help(parent, 2, TEXT_SOUND_HELP)
end

local function LoadCheck(parent, index, top, text, get, set)
    local column, row = (index - 1) % LOAD_COLUMNS, math.floor((index - 1) / LOAD_COLUMNS)
    return CheckAt(parent, column * (LOAD_WIDTH + GAP), top - row * TOGGLE_STEP, LOAD_WIDTH, text, get, set)
end

local function Rows(count)
    return math.ceil(count / LOAD_COLUMNS) * TOGGLE_STEP
end

local function ClassSpecs(classID)
    local specs = {}
    for i = 1, GetNumSpecializationsForClassID(classID) do
        local id, name = GetSpecializationInfoForClassID(classID, i)
        if id then specs[#specs + 1] = { id = tostring(id), name = name } end
    end
    return specs
end

function build.Load(parent)
    loadFrame = parent
    local y = 0
    Heading(parent, y, "ROLES")
    y = y - LABEL_HEIGHT
    for i = 1, #ROLES do
        local key = ROLES[i][1]
        LoadCheck(parent, i, y, ROLES[i][2],
            function(alert) return alert.roles[key] end,
            function(alert, value) alert.roles[key] = value or nil end)
    end
    y = y - Rows(#ROLES) - GAP
    Heading(parent, y, "CLASSES")
    y = y - LABEL_HEIGHT
    local n = 0
    for id = 1, CLASS_IDS do
        local name, file = GetClassInfo(id)
        if name then
            n = n + 1
            LoadCheck(parent, n, y, name,
                function(alert) return alert.classes[file] end,
                function(alert, value)
                    alert.classes[file] = value or nil
                    if value then return end
                    for _, spec in ipairs(ClassSpecs(id)) do alert.specs[spec.id] = nil end
                end)
        end
    end
    y = y - Rows(n) - GAP
    Heading(parent, y, "SPECS")
    specTop = y - LABEL_HEIGHT
    specNote = Label(parent, UI.SMALL_SIZE + 1, MUTE)
    specNote:SetPoint("TOPLEFT", 0, specTop)
    specNote:SetText(TEXT_SPECS_HELP)
    namesCell = CreateFrame("Frame", nil, parent)
    namesCell:SetSize(RIGHT_WIDTH, CELL_HEIGHT * 2)
    TextCell(namesCell, 0, 0, 4, "CHARACTER NAMES, SEPARATED BY COMMAS",
        function(alert) return alert.names end,
        function(alert, value) alert.names = value end)
    Help(namesCell, 1, TEXT_LOAD_HELP)
end

local function SpecCheck(i)
    local check = specChecks[i]
    if check then return check end
    check = Check(loadFrame, 0, 0, LOAD_WIDTH, "", function(value)
        Flush()
        selected.specs[specChecks[i].specID] = value or nil
        Changed()
    end)
    specChecks[i] = check
    return check
end

local function LayoutSpecs()
    local n = 0
    for id = 1, CLASS_IDS do
        local _, file = GetClassInfo(id)
        if file and selected.classes[file] then
            local colour = RAID_CLASS_COLORS[file]
            for _, spec in ipairs(ClassSpecs(id)) do
                n = n + 1
                local check = SpecCheck(n)
                check.specID = spec.id
                check:SetPoint("TOPLEFT", ((n - 1) % LOAD_COLUMNS) * (LOAD_WIDTH + GAP),
                    specTop - math.floor((n - 1) / LOAD_COLUMNS) * TOGGLE_STEP)
                check.label:SetText(spec.name)
                check.label:SetTextColor(colour.r, colour.g, colour.b)
                check:SetValue(selected.specs[spec.id])
                check:Show()
                check.label:Show()
            end
        end
    end
    for i = n + 1, #specChecks do
        specChecks[i]:Hide()
        specChecks[i].label:Hide()
    end
    specNote:SetShown(n == 0)
    namesCell:SetPoint("TOPLEFT", 0, specTop - math.max(Rows(n), TOGGLE_STEP) - GAP)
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

local function ConfirmDelete(alert)
    UI.Confirm(TEXT_CONFIRM_DELETE:format(alert.name), function()
        Alerts.Remove(alert)
        if selected == alert then selected = not raid and Alerts.List()[1] or nil end
        Render()
    end)
end

local function AlertMenu(alert)
    Flush()
    local function CopyValue(value)
        if type(value) ~= "table" then return value end
        local out = {}
        for k, v in pairs(value) do out[k] = CopyValue(v) end
        return out
    end
    local items = {}
    local function Add(label, run) items[#items + 1] = { label = label, run = run } end
    -- The raid answers a reminder check by name, so it is only offered for a name no other reminder shares.
    local same = 0
    for _, other in ipairs(Alerts.List()) do
        if other.name:lower() == alert.name:lower() then same = same + 1 end
    end
    if RT.CanLead() and same == 1 then
        Add(TEXT_MENU.check, function()
            RT.Versions.Check("E", alert.name)
            RT.Window.Open("versions")
        end)
    end
    Add(TEXT_MENU.duplicate, function()
        selected = Alerts.Duplicate(alert)
        aurasOpen = false
    end)
    for _, section in ipairs(MENU.order) do
        Add(TEXT_MENU.copy:format(section), function()
            local copied = { section = section, values = {} }
            for _, key in ipairs(MENU[section]) do copied.values[key] = CopyValue(alert[key]) end
            menuState.copied = copied
        end)
    end
    local from = menuState.copied
    if from then
        Add(TEXT_MENU.paste:format(from.section), function()
            for _, key in ipairs(MENU[from.section]) do alert[key] = CopyValue(from.values[key]) end
        end)
    end
    if alert.group ~= "" then Add(TEXT_MENU.ungroup, function() alert.group = "" end) end
    Add(TEXT_MENU.delete, function() ConfirmDelete(alert) end)

    local menuAnchor = menuState.anchor
    if not menuAnchor then
        menuAnchor = CreateFrame("Frame", nil, page)
        menuAnchor:SetSize(1, 1)
        menuAnchor.defaultLabel = ""
        function menuAnchor.Pick() end
        menuAnchor:SetScript("OnHide", UI.CloseMenu)
        menuState.anchor = menuAnchor
    end
    local labels = {}
    for i, item in ipairs(items) do labels[i] = item.label end
    menuAnchor.values, menuAnchor.value = labels, nil
    menuAnchor.onChange = function(_, index)
        items[index].run()
        Render()
    end
    local x, y = GetCursorPosition()
    local scale = menuAnchor:GetEffectiveScale()
    menuAnchor:ClearAllPoints()
    menuAnchor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    UI.OpenMenu(menuAnchor)
end

local function NewListRow()
    local row = CreateFrame("Button", nil, listContent, "BackdropTemplate")
    row:SetSize(LIST_WIDTH - UI.SCROLL_BAR - CARD_INSET * 2, LIST_ROW)
    row.name = Label(row, UI.BODY_SIZE, INK)
    row.name:SetPoint("TOPLEFT", 10, -5)
    row.name:SetWidth(LIST_WIDTH - UI.SCROLL_BAR - 20)
    row.name:SetWordWrap(false)
    row.sub = Label(row, UI.SMALL_SIZE, MUTE)
    row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then return AlertMenu(self.alert) end
        Flush()
        selected = self.alert
        Render()
    end)
    return row
end

local function RenderList()
    local list = Sorted()
    local y, heads, lastBoss = CARD_INSET, 0, nil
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
        row:SetPoint("TOPLEFT", CARD_INSET, -y)
        row:Show()
        y = y + LIST_ROW + 2
    end
    for i = #list + 1, #listRows do listRows[i]:Hide() end
    for i = heads + 1, #listHeads do listHeads[i]:Hide() end
    listContent:SetHeight(y + CARD_INSET)
end

function Render()
    if not page or not page:IsVisible() then return end
    allPane:SetShown(raid == nil)
    raidPane:SetShown(raid ~= nil)
    if raid and #raid.bosses == 1 then boss = raid.bosses[1] end
    local grid = raid ~= nil and boss == nil
    empty:ClearAllPoints()
    empty:SetPoint("TOPLEFT", grid and PAD or PAD * 2 + LIST_WIDTH, -PAD)
    empty:SetText(grid and TEXT_PICK_RAID or raid and TEXT_PICK_ABILITY or TEXT_PICK)
    if raid then RenderRaid() else RenderList() end
    local auras = aurasOpen and boss ~= nil
    aurasButton:SetPrimary(auras)
    aurasPane:SetShown(auras)
    if auras then aurasPane:ShowBoss(boss) end
    right:SetShown(selected ~= nil and not auras and not grid)
    empty:SetShown(grid or selected == nil and not auras)
    if not selected or auras or grid then return end
    title:SetText(selected.name:upper())
    sub:SetText(TEXT_SUB:format(BossName(selected), selected.group ~= "" and selected.group or selected.type))
    if not more then tab = TABS[1] end
    tabButtons.more:SetPrimary(more)
    right.extra:SetShown(more)
    for i = 1, #TABS do
        tabButtons[i]:SetShown(more or i == 1)
        tabButtons[i]:SetPrimary(TABS[i] == tab)
        tabFrames[i]:SetShown(TABS[i] == tab)
    end
    for i = 1, #controls do controls[i].control:SetValue(controls[i].get(selected)) end
    LayoutSpecs()
    Display.Sample(previewStrip, Alerts.Reminder(selected, selected.lead), math.max(1, selected.lead))
end

local function ShowPopup(importing, text)
    popup.importing = importing
    popup.title:SetText(importing and POPUP_TEXT.importTitle or POPUP_TEXT.exportTitle)
    popup.help:SetText(importing and POPUP_TEXT.importHelp or POPUP_TEXT.exportHelp)
    popup.go:SetLabel(importing and TEXT_IMPORT or POPUP_TEXT.done)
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
    RT.Print(POPUP_TEXT.imported:format(count))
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
    popup.go = Button(popup, POPUP_TEXT.done, true, ClosePopup)
    popup.go:SetPoint("BOTTOMLEFT", PAD, PAD)
    popup.cancel = Button(popup, POPUP_TEXT.cancel, false, function() popup:Hide() end)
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

local function Banner(parent, height, text)
    local banner = CreateFrame("Frame", nil, parent)
    banner:SetFrameLevel(parent:GetFrameLevel() + 1)
    banner.portrait = banner:CreateTexture(nil, "ARTWORK")
    banner.portrait:SetSize(height * 2, height)
    banner.portrait:SetPoint("BOTTOMLEFT")
    banner.portrait:SetTexCoord(unpack(PORTRAIT_CROP))
    banner.textX = height * 2
    banner.text = text
    return banner
end

-- The banner's text starts after the portrait, like a Dungeon Journal boss button.
local function ShowBanner(banner, b)
    local art = banner.art and BANNERS[b.encounter]
    if banner.art then
        banner.art:SetShown(art ~= nil)
        if art then
            banner.art:SetTexture(art.file)
            banner.art:SetTexCoord(unpack(art.crop))
        end
    end
    local portrait = not art and PORTRAITS[b.encounter]
    banner.portrait:SetTexture(portrait)
    banner.portrait:SetShown(portrait ~= nil)
    banner.text:SetPoint("LEFT", portrait and banner.textX or TEXT_INSET, 0)
end

-- The reminders a boss's page shows: grouped ones and ones for its abilities. Custom ones live on All reminders.
local function BossAlerts(b)
    local known = {}
    for _, id in ipairs(b.abilities) do known[id] = true end
    local list = {}
    for _, alert in ipairs(Alerts.List()) do
        if Alerts.IsFor(alert, b) and (alert.group ~= "" or known[alert.spellID]) then list[#list + 1] = alert end
    end
    return list
end

local function NewReminder(b, spellID)
    Flush()
    local alert = Alerts.New()
    alert.boss, alert.encounterID = b.name, b.encounter
    if spellID then
        alert.spellID = spellID
        alert.name = C_Spell.GetSpellName(spellID) or TEXT_ABILITY:format(spellID)
        for _, text in ipairs({ RT.Store.SharedText() or "", RT.Store.PersonalText() or "" }) do
            local timings = RT.Notes.Parse(text).timings[b.encounter]
            if timings and #alert.times == 0 and not alert.ownTimes then
                Alerts.SetCastTimes(alert, timings.casts, spellID)
            end
        end
        local builtIn = RT.Notes.BuiltIn(b.encounter)
        if builtIn and #alert.times == 0 and not alert.ownTimes then Alerts.SetCastTimes(alert, builtIn, spellID) end
    end
    selected = Alerts.Add(alert)
    tab = "Basics"
    aurasOpen = false
    Render()
end

local function Entry(i)
    local row = entries[i]
    if row then return row end
    row = CreateFrame("Button", nil, abilityContent, "BackdropTemplate")
    row:SetHeight(LIST_ROW)
    row:SetPoint("RIGHT", -CARD_INSET, 0)
    row.check = UI.Toggle(row, function(value)
        Flush()
        row.alert.enabled = value
        Render()
    end)
    row.check:SetPoint("LEFT", CHECK_X, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_ICON, ROW_ICON)
    row.name = Label(row, UI.BODY_SIZE, INK)
    row.name:SetPoint("RIGHT", -40, 0)
    row.name:SetJustifyV("MIDDLE")
    row.name:SetWordWrap(false)
    row.add = Button(row, TEXT_ADD.one, false, function(self) NewReminder(boss, self:GetParent().spellID) end)
    row.add.fixed = true
    row.add:SetWidth(UI.BUTTON_HEIGHT)
    row.add:SetPoint("RIGHT", -6, 0)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        local alert = self.alert or self.first
        if button == "RightButton" then
            if alert then AlertMenu(alert) end
            return
        end
        if not alert then
            if self.spellID then NewReminder(boss, self.spellID) end
            return
        end
        Flush()
        if not self.alert then tab = "Basics" end
        selected = alert
        aurasOpen = false
        Render()
    end)
    row:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(INK[1], INK[2], INK[3])
        if not self.spellID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(self.spellID)
        GameTooltip:AddLine(TEXT_ADD_HELP, MUTE[1], MUTE[2], MUTE[3])
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(unpack(self.edge))
        GameTooltip:Hide()
    end)
    entries[i] = row
    return row
end

local function PlaceName(row, after)
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", after, "RIGHT", GAP, 0)
    row.name:SetPoint("RIGHT", -40, 0)
end

local function AbilityRow(i, y, spellID, first, own)
    local row = Entry(i)
    row.spellID, row.alert, row.first = spellID, nil, first
    row:SetPoint("TOPLEFT", CARD_INSET, -y)
    row.check:Hide()
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", CHECK_X, 0)
    row.icon:Show()
    row.icon:SetTexture(C_Spell.GetSpellTexture(spellID))
    PlaceName(row, row.icon)
    local name = C_Spell.GetSpellName(spellID) or TEXT_ABILITY:format(spellID)
    if own then name = name .. "  " .. Alerts.TimesText(Alerts.TimesFor(own, own.phases[1])) end
    row.name:SetText(name)
    row.name:SetTextColor(unpack((not own or own.enabled) and INK or MUTE))
    row.add:Show()
    local on = own ~= nil and own == selected
    row.edge = on and AIR or BLACK
    Paint(row, on and RAISED or PANEL, row.edge)
    row:Show()
end

local function ReminderRow(i, y, alert)
    local row = Entry(i)
    row.spellID, row.alert, row.first = nil, alert, nil
    row:SetPoint("TOPLEFT", CARD_INSET + ROW_ICON + GAP * 2, -y)
    row.check:Show()
    row.check:SetValue(alert.enabled)
    local icon = alert.listIcon and C_Spell.GetSpellTexture(alert.listIcon)
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", row.check, "RIGHT", GAP, 0)
    row.icon:SetShown(icon ~= nil)
    row.icon:SetTexture(icon)
    PlaceName(row, icon and row.icon or row.check)
    row.name:SetText(alert.name .. "  " .. Alerts.TimesText(Alerts.TimesFor(alert, alert.phases[1])))
    row.name:SetTextColor(unpack(alert.enabled and INK or MUTE))
    row.add:Hide()
    local on = alert == selected
    row.edge = on and AIR or BLACK
    Paint(row, on and RAISED or PANEL, row.edge)
    row:Show()
end

local function GroupHead(i, y, name, list)
    local head = groupHeads[i]
    if not head then
        head = CreateFrame("Frame", nil, abilityContent)
        head:SetHeight(GROUP_HEAD)
        head:SetPoint("RIGHT", -CARD_INSET, 0)
        head.check = UI.Toggle(head, function(value)
            Flush()
            for _, alert in ipairs(head.list) do alert.enabled = value end
            Render()
        end)
        head.check:SetPoint("LEFT", CHECK_X, 0)
        head.check:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(TEXT_GROUP_HELP)
            GameTooltip:Show()
        end)
        head.check:SetScript("OnLeave", function() GameTooltip:Hide() end)
        head.name = Label(head, UI.SMALL_SIZE, MUTE)
        head.name:SetPoint("LEFT", head.check, "RIGHT", GAP, 0)
        head.name:SetPoint("RIGHT", -GAP, 0)
        head.name:SetWordWrap(false)
        groupHeads[i] = head
    end
    local all = true
    for _, alert in ipairs(list) do all = all and alert.enabled end
    head.list = list
    head.check:SetValue(all)
    head.name:SetText(name:upper())
    head:SetPoint("TOPLEFT", CARD_INSET, -y)
    head:Show()
end

local function RenderAbilities()
    local mine, grouped, groups = {}, {}, {}
    local known = {}
    for _, id in ipairs(boss.abilities) do known[id] = true end
    for _, alert in ipairs(BossAlerts(boss)) do
        local ability = alert.spellID and known[alert.spellID] and alert.spellID
        if ability then
            mine[ability] = mine[ability] or {}
            table.insert(mine[ability], alert)
        end
        if alert.group ~= "" then
            if not grouped[alert.group] then
                grouped[alert.group] = {}
                groups[#groups + 1] = alert.group
            end
            table.insert(grouped[alert.group], alert)
        end
    end
    table.sort(groups)
    local i, h, y = 0, 0, CARD_INSET
    for _, name in ipairs(groups) do
        h = h + 1
        GroupHead(h, y, name, grouped[name])
        y = y + GROUP_HEAD + 2
        for _, alert in ipairs(grouped[name]) do
            i = i + 1
            ReminderRow(i, y, alert)
            y = y + LIST_ROW + 2
        end
    end
    for _, id in ipairs(boss.abilities) do
        local own
        for _, alert in ipairs(mine[id] or {}) do
            if not own and alert.group == "" then own = alert end
        end
        i = i + 1
        AbilityRow(i, y, id, own or mine[id] and mine[id][1], own)
        y = y + LIST_ROW + 2
        for _, alert in ipairs(mine[id] or {}) do
            if alert.group == "" and alert ~= own then
                i = i + 1
                ReminderRow(i, y, alert)
                y = y + LIST_ROW + 2
            end
        end
    end
    for k = i + 1, #entries do entries[k]:Hide() end
    for k = h + 1, #groupHeads do groupHeads[k]:Hide() end
    abilityContent:SetHeight(y + CARD_INSET)
    abilityTitle:SetText(boss.name:upper())
    ShowBanner(abilityBanner, boss)
    local notes = {}
    if boss.encounter == 0 then notes[#notes + 1] = TEXT_NO_ENCOUNTER end
    if #boss.abilities == 0 then notes[#notes + 1] = TEXT_NO_ABILITIES end
    notes[#notes + 1] = RT.BossStats.For(boss.encounter)
    abilityNote:SetText(table.concat(notes, "\n"))
end

-- A raid with one boss opens its abilities with no Back button, so the title banner starts at the edge.
local function PlaceAbilityHead(single)
    local back = abilityView.back
    back:SetShown(not single)
    abilityBanner:ClearAllPoints()
    if single then
        abilityBanner:SetPoint("TOPLEFT", PAD, -PAD)
    else
        abilityBanner:SetPoint("TOPLEFT", back, "TOPRIGHT", GAP, 0)
    end
    abilityBanner:SetPoint("BOTTOMRIGHT", abilityView, "TOPLEFT", PAD + LIST_WIDTH, -PAD - UI.BUTTON_HEIGHT)
end

local function PlaceCards(count)
    local cols, gap = GRID.cols, GRID.gap
    local lines = math.max(1, math.ceil(count / cols))
    local room = UI.PAGE_HEIGHT - GRID.top - PAD - gap * (lines - 1)
    local h = math.max(GRID.minH, math.min(GRID.maxH, math.floor(room / lines)))
    local lastCount = count - (lines - 1) * cols
    for i = 1, count do
        local col, line = (i - 1) % cols, math.floor((i - 1) / cols)
        local shift = line == lines - 1 and (cols - lastCount) * (CARD_WIDTH + gap) / 2 or 0
        local row = bossRows[i]
        row:SetSize(CARD_WIDTH, h)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD + shift + col * (CARD_WIDTH + gap), -(GRID.top + line * (h + gap)))
    end
end

function RenderRaid()
    PlaceAbilityHead(#raid.bosses == 1)
    bossRows.view:SetShown(boss == nil)
    abilityView:SetShown(boss ~= nil)
    if boss then return RenderAbilities() end
    PlaceCards(math.min(#raid.bosses, MAX_BOSSES))
    local colour = RT.Window.RAID_COLOURS[raid.key]
    for i = 1, MAX_BOSSES do
        local row, b = bossRows[i], raid.bosses[i]
        row:SetShown(b ~= nil)
        if b then
            row.boss = b
            RT.Gradient(row.band, colour, colour, RT.Window.BAND_ALPHA, 0)
            row.name:SetText(b.name)
            ShowBanner(row.banner, b)
            local n = #BossAlerts(b)
            local stats = RT.BossStats.For(b.encounter)
            row.sub:SetText((n > 0 and TEXT_REMINDERS:format(n) or TEXT_NO_REMINDERS) .. (stats and "   " .. stats or ""))
        end
    end
end

local function BuildRaidPane()
    raidPane = CreateFrame("Frame", nil, page)
    raidPane:SetAllPoints()
    bossRows = { view = CreateFrame("Frame", nil, raidPane) }
    bossRows.view:SetAllPoints()
    for i = 1, MAX_BOSSES do
        local row = CreateFrame("Button", nil, bossRows.view, "BackdropTemplate")
        Paint(row, PANEL, BLACK)
        row:SetBackdropColor(PANEL[1], PANEL[2], PANEL[3], GRID.shade)
        local text = CreateFrame("Frame", nil, row)
        text:SetPoint("TOP")
        text:SetPoint("BOTTOMRIGHT", -TEXT_INSET, 0)
        row.banner = Banner(row, GRID.portrait, text)
        row.banner:SetPoint("TOPLEFT", 1, -1)
        row.banner:SetPoint("BOTTOMRIGHT", -1, 1)
        row.banner.portrait:ClearAllPoints()
        row.banner.portrait:SetPoint("LEFT")
        text:SetFrameLevel(row.banner:GetFrameLevel() + 1)
        -- The same band as the section header above, in the raid's colour.
        row.band = row.banner:CreateTexture(nil, "BACKGROUND")
        row.band:SetAllPoints()
        row.band:SetColorTexture(1, 1, 1, 1)
        local hover = row.banner:CreateTexture(nil, "OVERLAY")
        hover:SetAllPoints()
        hover:SetColorTexture(1, 1, 1, GRID.hover)
        hover:Hide()
        row:SetScript("OnEnter", function() hover:Show() end)
        row:SetScript("OnLeave", function() hover:Hide() end)
        row.name = Label(text, GRID.nameSize, INK)
        row.name:SetPoint("LEFT", 0, 8)
        row.name:SetPoint("RIGHT")
        row.name:SetJustifyV("MIDDLE")
        row.name:SetWordWrap(false)
        row.sub = Label(text, UI.SMALL_SIZE + 1, MUTE)
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
        row.sub:SetPoint("RIGHT")
        row.sub:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            Flush()
            boss = self.boss
            Render()
        end)
        bossRows[i] = row
    end

    abilityView = CreateFrame("Frame", nil, raidPane)
    abilityView:SetPoint("TOPLEFT")
    abilityView:SetPoint("BOTTOMLEFT")
    abilityView:SetWidth(PAD * 2 + LIST_WIDTH)
    local back = Button(abilityView, TEXT_BACK, false, function()
        Flush()
        boss, selected, aurasOpen = nil, nil, false
        Render()
    end)
    back:SetPoint("TOPLEFT", PAD, -PAD)
    abilityView.back = back
    abilityBanner = Banner(abilityView, UI.BUTTON_HEIGHT)
    abilityBanner.art = abilityBanner:CreateTexture(nil, "BACKGROUND")
    abilityBanner.art:SetAllPoints()
    Display.FrameBorder(abilityBanner)
    abilityTitle = Label(abilityBanner, UI.BODY_SIZE, INK)
    abilityTitle:SetPoint("RIGHT", -GAP, 0)
    abilityTitle:SetWordWrap(false)
    abilityBanner.text = abilityTitle
    abilityNote = Label(abilityView, UI.SMALL_SIZE + 1, MUTE)
    abilityNote:SetPoint("TOPLEFT", back, "BOTTOMLEFT", 0, -GAP * 2)
    abilityNote:SetWidth(LIST_WIDTH)
    -- A custom reminder has no ability casts to time it, so it opens on All reminders where its times are set.
    local custom = Button(abilityView, TEXT_ADD.general, true, function()
        NewReminder(boss)
        local alert = selected
        RT.Window.Open("alerts")
        selected = alert
        Render()
    end)
    custom:SetPoint("BOTTOMLEFT", PAD, PAD)
    local test = Button(abilityView, TEXT_TEST_PULL, false, function()
        if RT.Engine.IsTestPull() then return RT.Engine.Stop() end
        Flush()
        if not RT.Engine.TestPull(boss) then RT.Print(TEXT_TEST_NOTHING) end
    end)
    test:SetPoint("LEFT", custom, "RIGHT", GAP, 0)
    aurasButton = Button(abilityView, TEXT_AURAS, false, function()
        Flush()
        aurasOpen = not aurasOpen
        Render()
    end)
    aurasButton:SetPoint("LEFT", test, "RIGHT", GAP, 0)
    RT.Listen("TestPullStarted", function() test:SetLabel(TEXT_TEST_STOP) end)
    RT.Listen("TestEnded", function() test:SetLabel(TEXT_TEST_PULL) end)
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
        ConfirmDelete(selected)
    end)
    deleteButton:SetPoint("TOPRIGHT")
    local preview = Button(right, TEXT_PREVIEW, false, function()
        Flush()
        Display.Show(Alerts.Reminder(selected, selected.lead), math.max(1, selected.lead))
    end)
    preview:SetPoint("RIGHT", deleteButton, "LEFT", -GAP, 0)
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
    right.extra = CreateFrame("Frame", nil, fields)
    right.extra:SetPoint("TOPLEFT", 2 * (CELL_WIDTH + GAP), 0)
    right.extra:SetSize(CELL_WIDTH * 2 + GAP, CELL_HEIGHT)
    TextCell(right.extra, 0, 0, 1, "GROUP",
        function(alert) return alert.group end,
        function(alert, value) alert.group = value end)
    TextCell(right.extra, 1, 0, 1, "BOSS ID",
        function(alert) return alert.encounterID ~= 0 and alert.encounterID or "" end,
        function(alert, value) alert.encounterID = tonumber(value) or 0 end)

    previewStrip = CreateFrame("Frame", nil, right, "BackdropTemplate")
    previewStrip:SetPoint("TOPLEFT", 0, -(HEAD_TOP + CELL_HEIGHT))
    previewStrip:SetSize(RIGHT_WIDTH, PREVIEW_HEIGHT)
    previewStrip:SetClipsChildren(true)
    Paint(previewStrip, STUDIO, BLACK)
    local label = Label(previewStrip, UI.SMALL_SIZE, MUTE)
    label:SetPoint("TOPLEFT", GAP + 2, -GAP)
    label:SetText(TEXT_PREVIEW_LABEL)

    local tabTop = HEAD_TOP + CELL_HEIGHT + PREVIEW_HEIGHT + GAP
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
        tabFrames[i]:SetPoint("TOPLEFT", 0, -(tabTop + UI.BUTTON_HEIGHT + GAP * 2))
        tabFrames[i]:SetPoint("BOTTOMRIGHT")
        build[TABS[i]](tabFrames[i])
    end
    tabButtons.more = Button(right, TEXT_MORE, false, function()
        Flush()
        more = not more
        Render()
    end)
    tabButtons.more:SetPoint("TOPRIGHT", 0, -tabTop)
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
    aurasPane = UI.BossAuras(page)
    aurasPane:SetPoint("TOPLEFT", PAD * 2 + LIST_WIDTH, -PAD)
    aurasPane:SetPoint("BOTTOMRIGHT", -PAD, PAD)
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
                raid, boss, aurasOpen = forRaid, nil, false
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
    RT.Window.AddPage("raids." .. r.key, r.name, Tab(r, #r.bosses == 1 and LEAD_ONE_BOSS or LEAD_RAID))
end
RT.Window.AddPage("alerts", "All reminders", Tab(nil, LEAD))
