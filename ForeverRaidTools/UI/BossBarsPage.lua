-- BossBarsPage.lua: the Boss Bars section: the look of the boss bars and emphasized bars, per-ability choices, and the game's own boss timeline settings.
local _, RT = ...

local UI, Display, BossBars = RT.UI, RT.Display, RT.BossBars
local Label, Paint = UI.Label, UI.Paint
local INK, MUTE, PANEL, PANEL2, RULE = UI.INK, UI.MUTE, UI.PANEL, UI.PANEL2, UI.RULE
local PAD, GAP = UI.PAD, UI.GAP

local LEAD = "The game's boss timeline as bars, in raids. Start test plays the game's sample events; Size and Move drags the bars."
local LEAD_ABILITIES = "Per ability, for every boss: hide its bar, keep it out of the emphasized bars, give it a colour, count it down or play a sound."
local TEXT_TEST, TEXT_TEST_BUTTON = "Try the bars with the game's sample events", "Start / Stop"
local TEXT_MOVE, TEXT_MOVE_BUTTON = "Drag the bars where you want them", "Size and Move"
local TEXT_RAID, TEXT_BOSS = "RAID", "BOSS"
local TEXT_NONE = "This boss has no abilities known yet."
local TEXT_SOUND_NONE, TEXT_COUNT_OFF = "None", "Off"
local TEXT_COUNT = "Last %d s"
local HEADS = { "ABILITY", "BAR", "EMPHASIZE", "OWN COLOUR", "COUNT DOWN", "SOUND" }
local COLUMN_X = { 0, 330, 400, 500, 610, 740 }
local DROPDOWN_WIDTH = 120
local ROW_HEIGHT, ICON_SIZE = 34, 22
local COUNTS = { 3, 5 }
local DEFAULT_COLOUR = { r = 1, g = 0.294, b = 0.294 }
local ALIGN = { "Left", "Center", "Right" }

local TABS = {
    { id = "general", name = "General", store = "bossBar", groups = {
        { title = "BOSS BARS", note = "The game's Boss Timeline setting must stay on.", rows = {
            { "toggle", "enabled", "Show boss bars" },
            { "button", TEXT_TEST, function() BossBars.Test() end, TEXT_TEST_BUTTON },
            { "button", TEXT_MOVE, function()
                if Display.IsUnlocked() then Display.Lock() else Display.Unlock() end
            end, TEXT_MOVE_BUTTON },
            { "toggle", "fillUp", "Fill the bars up instead of draining them" },
            { "slider", "limit", "Most bars at once", 1, 20, 1 },
        } },
        { title = "BAR LOOK", rows = {
            { "texture", "texture", "Bar texture" },
            { "colour", "fill", "Bar colour" },
            { "colour", "back", "Background colour" },
            { "slider", "spacing", "Spacing", -5, 20, 1 },
            { "toggle", "border", "Border" },
            { "dropdown", "borderStyle", "Border style", RT.Media.BORDERS },
        } },
    } },
    { id = "text", name = "Text", store = "bossBar", groups = {
        { title = "FONT", rows = {
            { "font", "font", "Font" },
            { "toggle", "slug", "Slug font (sharper text)" },
            { "slider", "size", "Font size", 8, 40, 1 },
            { "dropdown", "outline", "Outline", { "None", "Thin", "Thick" } },
            { "toggle", "mono", "Sharp edges (monochrome)" },
            { "colour", "ink", "Text colour" },
        } },
        { title = "ABILITY NAME", rows = {
            { "toggle", "showName", "Show the ability's name" },
            { "dropdown", "nameAlign", "Align", ALIGN },
        } },
        { title = "TIME LEFT", rows = {
            { "toggle", "showTime", "Show the time left" },
            { "dropdown", "timeAlign", "Align", ALIGN },
            { "slider", "decimals", "Tenths of a second under (s)", 0, 10, 1 },
        } },
    } },
    { id = "icon", name = "Icon", store = "bossBar", groups = {
        { title = "SPELL ICON", rows = {
            { "toggle", "icon", "Show the spell icon" },
            { "dropdown", "iconSide", "Side", { "Left", "Right" } },
            { "slider", "zoom", "Zoom (%)", 0, 40, 1 },
            { "slider", "iconGap", "Gap from the bar", 0, 20, 1 },
        } },
        { title = "ROLE AND DANGER ICONS", note = "Small icons the game gives some abilities: tank, healer, damage, deadly, enrage and dispel types.", rows = {
            { "toggle", "roleIcons", "Show role icons" },
            { "toggle", "dangerIcons", "Show danger icons" },
        } },
    } },
    { id = "bars", name = "Bars", store = "bossBar", groups = {
        { title = "SIZE AND GROWTH", rows = {
            { "slider", "width", "Width", 80, 550, 1 },
            { "slider", "height", "Height", 10, 60, 1 },
            { "dropdown", "grow", "Grow direction", { "Up", "Down" } },
        } },
    } },
    { id = "emphasized", name = "Emphasized", store = "bossEmph", groups = {
        { title = "EMPHASIZED BARS", note = "A boss bar close to firing turns bigger and takes its own colour.", rows = {
            { "toggle", "enabled", "Use emphasized bars" },
            { "slider", "at", "When this much is left (s)", 3, 30, 1 },
            { "toggle", "move", "Move them to their own spot" },
            { "dropdown", "grow", "Grow direction", { "Down", "Up" } },
        } },
        { title = "EMPHASIZED LOOK", rows = {
            { "slider", "width", "Width", 80, 550, 1 },
            { "slider", "height", "Height", 10, 60, 1 },
            { "texture", "texture", "Bar texture" },
            { "colour", "fill", "Bar colour" },
            { "font", "font", "Font" },
            { "toggle", "slug", "Slug font (sharper text)" },
            { "slider", "size", "Font size", 8, 40, 1 },
            { "colour", "ink", "Text colour" },
            { "slider", "spacing", "Spacing", -5, 20, 1 },
            { "toggle", "icon", "Show the spell icon" },
            { "toggle", "border", "Border" },
            { "dropdown", "borderStyle", "Border style", RT.Media.BORDERS },
        } },
    } },
}

for _, tab in ipairs(TABS) do
    local key = "Boss Bars/" .. tab.name
    UI.DeclareGroups(key, RT.SettingsStore(tab.store), tab.groups)
    RT.Window.AddPage("bossbars." .. tab.id, tab.name, { settings = key, lead = LEAD })
end

local cvars = { listeners = {} }
function cvars.Get(key) return C_CVar.GetCVarBool(key) end
function cvars.Default() return false end
function cvars.Set(key, value)
    C_CVar.SetCVar(key, value and "1" or "0")
    for i = 1, #cvars.listeners do cvars.listeners[i]() end
end
function cvars.OnChange(fn) cvars.listeners[#cvars.listeners + 1] = fn end

local gameKey = "Boss Bars/Game timeline"
local game = UI.DeclareGroups(gameKey, RT.SettingsStore("bossBar"), {
    { title = "THE GAME'S TIMELINE", rows = {
        { "toggle", "hideBlizzard", "Hide it while boss bars show", hidden = function() return not EncounterTimeline end },
    } },
})
local rows = {}
for _, row in ipairs({
    { "toggle", "encounterTimelineHideLongCountdowns", "Hide long countdowns" },
    { "toggle", "encounterTimelineHideQueuedCountdowns", "Hide queued countdowns" },
    { "toggle", "encounterTimelineShowSequenceCount", "Number repeated casts in the spell name" },
    { "toggle", "encounterTimelineIconographyEnabled", "Show role and danger icons" },
}) do rows[#rows + 1] = UI.SettingRows.toggle(row) end
game:Card({ id = "cvars", name = "Game settings", order = 2, open = true, store = cvars, rows = rows,
    summary = "The game's own boss timeline settings. Hiding other roles' abilities can only be changed in the game's options." })
RT.Window.AddPage("bossbars.game", "Game timeline", { settings = gameKey, lead = LEAD })

local raid, boss
local rowsShown = {}
local content, raidPick, bossPick, none

local function Entry(spellID)
    local list = BossBars.Abilities()
    list[spellID] = list[spellID] or {}
    return list[spellID]
end

local function Saved()
    RT.Fire("SettingsChanged")
end

local function NewRow(i)
    local row = CreateFrame("Frame", nil, content, "BackdropTemplate")
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * (ROW_HEIGHT + 2))
    row:SetPoint("RIGHT")
    Paint(row, PANEL, PANEL)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetPoint("LEFT", GAP, 0)
    row.name = Label(row, UI.BODY_SIZE, INK)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
    row.name:SetWidth(COLUMN_X[2] - ICON_SIZE - GAP * 3)
    row.name:SetWordWrap(false)
    row.bar = UI.Toggle(row, function(value)
        Entry(row.spellID).off = not value or nil
        Saved()
    end)
    row.bar:SetPoint("LEFT", COLUMN_X[2], 0)
    row.emph = UI.Toggle(row, function(value)
        Entry(row.spellID).noEmph = not value or nil
        Saved()
    end)
    row.emph:SetPoint("LEFT", COLUMN_X[3], 0)
    row.own = UI.Toggle(row, function(value)
        local entry = Entry(row.spellID)
        entry.colour = value and (entry.colour or DEFAULT_COLOUR) or nil
        row.swatch:SetValue(entry.colour or DEFAULT_COLOUR)
        Saved()
    end)
    row.own:SetPoint("LEFT", COLUMN_X[4], 0)
    row.swatch = UI.Swatch(row, function(value)
        Entry(row.spellID).colour = value
        row.own:SetValue(true)
        Saved()
    end)
    row.swatch:SetPoint("LEFT", row.own, "RIGHT", GAP, 0)
    local counts = { TEXT_COUNT_OFF }
    for _, n in ipairs(COUNTS) do counts[#counts + 1] = TEXT_COUNT:format(n) end
    row.count = UI.Dropdown(row, counts, nil, function(value)
        Entry(row.spellID).countdown = tonumber(value:match("%d+"))
        Saved()
    end)
    row.count:SetWidth(DROPDOWN_WIDTH)
    row.count:SetPoint("LEFT", COLUMN_X[5], 0)
    local sounds = { TEXT_SOUND_NONE }
    for _, name in ipairs(RT.AuraSounds.SOUNDS) do sounds[#sounds + 1] = name end
    row.sound = UI.Dropdown(row, sounds, nil, function(value)
        Entry(row.spellID).sound = value ~= TEXT_SOUND_NONE and value or nil
        if value ~= TEXT_SOUND_NONE then Display.PlaySound(value) end
        Saved()
    end)
    row.sound:SetWidth(DROPDOWN_WIDTH)
    row.sound:SetPoint("LEFT", COLUMN_X[6], 0)
    rowsShown[i] = row
    return row
end

local function RenderAbilities()
    raidPick:SetValue(raid.name)
    wipe(bossPick.values)
    for _, b in ipairs(raid.bosses) do bossPick.values[#bossPick.values + 1] = b.name end
    bossPick:SetValue(boss.name)
    for i, spellID in ipairs(boss.abilities) do
        local row = rowsShown[i] or NewRow(i)
        local entry = BossBars.Abilities()[spellID] or {}
        row.spellID = spellID
        row.icon:SetTexture(C_Spell.GetSpellTexture(spellID))
        row.name:SetText(C_Spell.GetSpellName(spellID) or tostring(spellID))
        row.bar:SetValue(not entry.off)
        row.emph:SetValue(not entry.noEmph)
        row.own:SetValue(entry.colour ~= nil)
        row.swatch:SetValue(entry.colour or DEFAULT_COLOUR)
        row.count:SetValue(entry.countdown and TEXT_COUNT:format(entry.countdown) or TEXT_COUNT_OFF)
        row.sound:SetValue(entry.sound or TEXT_SOUND_NONE)
        row:Show()
    end
    for i = #boss.abilities + 1, #rowsShown do rowsShown[i]:Hide() end
    content:SetHeight(math.max(1, #boss.abilities * (ROW_HEIGHT + 2)))
    none:SetShown(#boss.abilities == 0)
end

local function BuildAbilities(parent)
    raid = RT.RaidData[1]
    boss = raid.bosses[1]
    local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    card:SetPoint("TOPLEFT", PAD, -PAD)
    card:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    Paint(card, PANEL2, RULE)
    local raids = {}
    for _, r in ipairs(RT.RaidData) do raids[#raids + 1] = r.name end
    local raidLabel = Label(card, UI.SMALL_SIZE, MUTE)
    raidLabel:SetPoint("TOPLEFT", PAD, -PAD)
    raidLabel:SetText(TEXT_RAID)
    raidPick = UI.Dropdown(card, raids, nil, function(value)
        for _, r in ipairs(RT.RaidData) do
            if r.name == value then raid, boss = r, r.bosses[1] end
        end
        RenderAbilities()
    end)
    raidPick:SetWidth(220)
    raidPick:SetPoint("TOPLEFT", raidLabel, "BOTTOMLEFT", 0, -4)
    local bossLabel = Label(card, UI.SMALL_SIZE, MUTE)
    bossLabel:SetPoint("LEFT", raidLabel, "LEFT", 220 + GAP * 2, 0)
    bossLabel:SetText(TEXT_BOSS)
    bossPick = UI.Dropdown(card, {}, nil, function(value)
        for _, b in ipairs(raid.bosses) do
            if b.name == value then boss = b end
        end
        RenderAbilities()
    end)
    bossPick:SetWidth(220)
    bossPick:SetPoint("TOPLEFT", bossLabel, "BOTTOMLEFT", 0, -4)
    local top = PAD + 16 + UI.BUTTON_HEIGHT + PAD
    for i, head in ipairs(HEADS) do
        local label = Label(card, UI.SMALL_SIZE, MUTE)
        label:SetPoint("TOPLEFT", PAD + COLUMN_X[i], -top)
        label:SetText(head)
    end
    local scroll = CreateFrame("ScrollFrame", "ForeverRaidToolsBossAbilityScroll", card, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", PAD, -(top + 18))
    scroll:SetPoint("BOTTOMRIGHT", -PAD - UI.SCROLL_BAR, PAD)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(UI.PAGE_WIDTH - PAD * 4 - UI.SCROLL_BAR, 1)
    scroll:SetScrollChild(content)
    none = Label(card, UI.BODY_SIZE, MUTE)
    none:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, -GAP)
    none:SetText(TEXT_NONE)
end

RT.Window.AddPage("bossbars.abilities", "Abilities", {
    lead = LEAD_ABILITIES,
    Build = BuildAbilities,
    Show = function() RenderAbilities() end,
})
