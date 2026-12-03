-- Timeline.lua: the Timeline screen: a boss's ability rows and casts, its phases and a note's reminders on one zoomable time axis; the cast and phase times the raid leader sets are kept in the note.
local _, RT = ...

local Notes, Store, Engine, Comms, UI = RT.Notes, RT.Store, RT.Engine, RT.Comms, RT.UI
local Paint, Label, Button, Well = UI.Paint, UI.Label, UI.Button, UI.Well
local STUDIO, PANEL, PANEL2, RULE, INK, MUTE, AIR = UI.STUDIO, UI.PANEL, UI.PANEL2, UI.RULE, UI.INK, UI.MUTE, UI.AIR
local PAD, GAP = UI.PAD, UI.GAP
local T = RT.THEME

local LABEL_COL = 190
local FLAG_HEIGHT, RULER_HEIGHT = 22, 18
local ROW_HEIGHT, ROW_GAP, ROW_ICON = 24, 2, 18
local LANES_GAP, ICON, LANE_STEP = 10, 24, 26
local CAST_INSET, CAST_MIN = 3, 3
local TOOLBAR_TOP = PAD
local BOX_TOP = TOOLBAR_TOP + UI.BUTTON_HEIGHT + PAD
local HINT_HEIGHT = 16
local VIEW_WIDTH = UI.PAGE_WIDTH - PAD * 2 - LABEL_COL - 2
local VIEW_HEIGHT = UI.PAGE_HEIGHT - BOX_TOP - PAD - HINT_HEIGHT - GAP - 2
local PRE_PULL, MIN_LENGTH, TAIL = 20, 300, 60
local MIN_PPS, MAX_PPS, ZOOM = 0.5, 20, 1.2
local TICK_STEPS = { 5, 10, 15, 30, 60, 120, 300 }
local TICK_MIN_PIXELS = 60
local DRAG_THRESHOLD, EDGE_GRAB = 3, 5
local NEW_PHASE_GAP, NEW_CAST_DUR, MIN_PHASE_GAP = 60, 2, 10
local FOLLOW_MARGIN = 40
local DROPDOWN_WIDTH = 220
local ICON_CROP = 0.08
local FLAG_LEVEL, REMINDER_LEVEL, OVERLAY_LEVEL = 6, 4, 10
local FIELD_HEIGHT = 16 + UI.BUTTON_HEIGHT + GAP
local POPUP_WIDTH, POPUP_HEIGHT = 460, 262 + FIELD_HEIGHT
local PHASE_COLOUR = { 1, 0.702, 0.255 }
local PULL_COLOUR = { T.accent2.r, T.accent2.g, T.accent2.b }
local PLAYHEAD_COLOUR = { 0.078, 0.961, 0.341 }
local BAND = { 0, 0, 0, 0.18 }
local TICK_COLOUR = { 0.173, 0.184, 0.2 }
local CAST_COLOURS = {
    { 1, 0.549, 0.259 }, { 1, 0.831, 0.278 }, { 0.788, 0.643, 0.416 }, { 1, 0.353, 0.373 },
    { 0.655, 0.482, 1 }, { 0.494, 0.878, 0.506 }, { 0.302, 0.71, 0.961 }, { 0.604, 0.631, 0.671 },
}

local LEAD = "The boss's abilities, its phases and a note's reminders on one time axis. Raid leaders set the cast and phase times with Edit timings; they are saved in the note and go to the raid with it."
local TEXT = {
    NO_SETS = "No notes yet. Make one on the Notes screen first.",
    NO_BOSS = "This note has no boss yet. Pick one on the Notes screen.",
    MINE = "My reminders",
    ALL = "All reminders",
    EDIT = "Edit timings",
    DONE = "Done editing",
    SIM = "Simulate",
    SIM_STOP = "Stop simulation",
    SEND = "Send to raid",
    ADD_PHASE = "+ Phase",
    BUILT_IN = "Use built-in times",
    ADD_ROW = "+ Add row",
    NEW_ROW = "New row",
    MINE_SUFFIX = " (mine)",
    RECEIVED = "Received from %s",
    NONE = "-",
    PULL = "Pull",
    PHASE_AT = "Phase %d - %s",
    PHASES = "PHASES",
    ABILITIES = "ABILITIES",
    REMINDERS = "REMINDERS",
    SPELL = "Spell %s",
    UNPLACED = "%d with no phase time",
    UNPLACED_TIP = "These reminders are in a phase with no start time, so they are not on the timeline and will not fire. Add the phase with Edit timings.",
    NOTHING = "None of these reminders are after this point of the timeline.",
    CAST_TIP = "%s, %ds",
    REMINDER_TIP = "%s\nPhase %d +%s (%s)",
    ROW_TIP = "Show or hide this row",
    HINT_VIEW = "|cff4db5f5Scroll|r to zoom   |cff4db5f5Right-drag|r to pan   |cff4db5f5Click|r a boss cast to assign a cooldown   |cff4db5f5Double-click|r under the rows to add a reminder   |cff4db5f5Click|r to edit   |cff4db5f5Drag|r to move   |cff4db5f5Alt-drag|r to copy   |cff4db5f5Middle-click|r to delete",
    HINT_EDIT = "|cffffb341Editing timings|r   |cff4db5f5Double-click|r a row to add a cast   |cff4db5f5Drag|r a cast, or its end for its length   |cff4db5f5Drag|r a phase flag   |cff4db5f5Middle-click|r to remove   |cff4db5f5Double-click|r a row name to rename",
    ADD = "Add",
    SAVE = "Save",
    DELETE = "Delete",
    CANCEL = "Cancel",
    ADD_TITLE = "ADD REMINDER",
    EDIT_TITLE = "EDIT REMINDER",
    ASSIGN_TITLE = "ASSIGN A COOLDOWN: %s",
    PLAYER = "PLAYER",
    COOLDOWN = "COOLDOWN",
    PICK_PLAYER = "Pick a player",
    PICK_COOLDOWN = "Pick a cooldown",
    FALLBACK = "Reminder",
    CHANGED = "That note changed while the box was open. Nothing was saved; try again.",
}
-- Spell IDs from the Forever trainers (first rank); the reminder only needs the icon and name.
local COOLDOWNS = {
    { "DRUID", "Tranquility", 740 }, { "DRUID", "Innervate", 29166 }, { "DRUID", "Rebirth", 20484 },
    { "DRUID", "Barkskin", 22812 }, { "DRUID", "Challenging Roar", 5209 },
    { "MAGE", "Evocation", 12051 },
    { "PALADIN", "Lay on Hands", 633 }, { "PALADIN", "Blessing of Protection", 1022 },
    { "PALADIN", "Blessing of Sacrifice", 6940 }, { "PALADIN", "Divine Intervention", 19752 },
    { "PALADIN", "Divine Shield", 642 }, { "PALADIN", "Divine Protection", 498 },
    { "PRIEST", "Fear Ward", 6346 }, { "PRIEST", "Prayer of Healing", 596 }, { "PRIEST", "Psychic Scream", 8122 },
    { "SHAMAN", "Mana Tide Totem", 17354 }, { "SHAMAN", "Tremor Totem", 8143 }, { "SHAMAN", "Healing Stream Totem", 5394 },
    { "WARLOCK", "Soulstone", 693 },
    { "WARRIOR", "Shield Wall", 871 }, { "WARRIOR", "Challenging Shout", 1161 },
}
local FIELDS = {
    { key = "ph", label = "PHASE" },
    { key = "time", label = "TIME (SECONDS)" },
    { key = "spellid", label = "SPELL ID" },
    { key = "dur", label = "SHOW FOR (S)" },
    { key = "tag", label = "WHO", span = 2 },
    { key = "glowunit", label = "GLOW FRAMES OF", span = 2 },
    { key = "text", label = "TEXT", span = 4 },
}

local page, setDropdown, bossDropdown, viewButton, editButton, simButton, sendButton, phaseButton
local box, labels, view, overlay, message, hint, badge, cursorLine, cursorTime, playhead, separator
local popup, renamer, addRowButton
local headReminders
local sets, setIndex, picked = {}, 1, false
local bossIndex, bossKey = 1, nil
local viewAll, editing = false, false
local pps, x0 = 3, -PRE_PULL
local data
local hidden = {}
local drag
local simStart, simFrom
local rowLabels, bands, casts, flags, ticks, icons = {}, {}, {}, {}, {}, {}
local setLabels, bossNames = {}, {}
local received

local function CursorX()
    return GetCursorPosition() / view:GetEffectiveScale() - view:GetLeft()
end

local function CursorY()
    return view:GetTop() - select(2, GetCursorPosition()) / view:GetEffectiveScale()
end

local function X(seconds)
    return (seconds - x0) * pps
end

local function Seconds(x)
    return x / pps + x0
end

local function Round(n)
    return math.floor(n + 0.5)
end

local function Clock(seconds)
    return (seconds < 0 and "-" or "") .. UI.Clock(seconds)
end

local function RowY(index)
    return FLAG_HEIGHT + RULER_HEIGHT + (index - 1) * (ROW_HEIGHT + ROW_GAP)
end

local function RemindersTop()
    return RowY(#data.rows + (editing and 2 or 1)) + LANES_GAP
end

local function Clamp()
    x0 = math.min(x0, data.length - VIEW_WIDTH / pps)
    x0 = math.max(x0, -PRE_PULL)
end

local function ReceivedNote()
    local db = Store.Received()
    if not db then return nil end
    if not received or received.text ~= db.text then
        received = { name = TEXT.RECEIVED:format(db.sender), text = db.text }
    end
    return received
end

local function CurrentSet()
    local entry = sets[setIndex]
    if entry and entry.kind == "received" then return ReceivedNote(), entry end
    return entry and Store.Get(entry.kind, entry.id), entry
end

local function ListSets()
    local keep = sets[setIndex]
    sets = {}
    for _, kind in ipairs({ "shared", "personal" }) do
        for _, note in ipairs(Store.List(kind)) do
            sets[#sets + 1] = { kind = kind, id = note.id }
            if keep and keep.kind == kind and keep.id == note.id then setIndex = #sets end
        end
    end
    if Store.Received() then
        sets[#sets + 1] = { kind = "received", id = 0 }
        if keep and keep.kind == "received" then setIndex = #sets end
    end
    if setIndex > #sets then setIndex = 1 end
end

local Draw

local function SaveText(text)
    if data.readOnly then return Draw() end
    Store.Save(data.entry.kind, data.entry.id, data.note.name, text)
end

local function SpellName(id)
    return C_Spell.GetSpellName(id) or TEXT.SPELL:format(id)
end

local function PhaseAt(seconds)
    local phase, start = 1, 0
    for p, at in pairs(data.starts) do
        if at <= seconds and at >= start then phase, start = p, at end
    end
    return phase, seconds - start
end

local function BossFor(encounterID)
    for _, raid in ipairs(RT.RaidData) do
        for _, boss in ipairs(raid.bosses) do
            if boss.encounter == encounterID then return boss, raid end
        end
    end
end

local function Collect()
    data = nil
    local note, entry = CurrentSet()
    if not note then return end
    local parsed = Notes.Parse(note.text)
    data = { note = note, entry = entry, parsed = parsed, rows = {}, readOnly = entry.kind == "received" }
    if data.readOnly then editing = false end
    local names = {}
    for i, encounter in ipairs(parsed.encounters) do
        local boss = BossFor(encounter.id)
        names[i] = boss and boss.name or encounter.name or tostring(encounter.id)
    end
    data.bossNames = names
    if bossIndex > #parsed.encounters then bossIndex = 1 end
    local encounter = parsed.encounters[bossIndex]
    if not encounter then return end

    local timings = parsed.timings[encounter.id] or { phases = {}, rows = {}, casts = {} }
    data.encounterID, data.timings, data.starts = encounter.id, timings, Notes.PhaseStarts(timings)
    Engine.pullBoss = encounter.id
    local byKey = {}
    local function Row(key, name)
        if not byKey[key] then
            local spellID = tonumber(key)
            byKey[key] = { key = key, spellID = spellID, name = name or (spellID and SpellName(spellID)) or key, casts = {} }
            data.rows[#data.rows + 1] = byKey[key]
        end
        return byKey[key]
    end
    local boss = BossFor(encounter.id)
    for _, spellID in ipairs(boss and boss.abilities or {}) do Row(tostring(spellID)) end
    for _, row in ipairs(timings.rows) do
        local r = Row(row.key, row.name)
        r.name, r.line = row.name or r.name, row.line
    end
    local length = MIN_LENGTH
    for _, at in pairs(data.starts) do length = math.max(length, at + TAIL) end
    for _, cast in ipairs(timings.casts) do
        local r = Row(cast.row)
        r.casts[#r.casts + 1] = cast
        if data.starts[cast.phase] then length = math.max(length, data.starts[cast.phase] + cast.time + cast.dur + TAIL) end
    end
    for i, row in ipairs(data.rows) do row.colour = CAST_COLOURS[(i - 1) % #CAST_COLOURS + 1] end

    local me, S = Engine.Me(), RT.Settings()
    local colours = UI.RaidColours()
    data.reminders, data.unplaced = {}, 0
    for _, row in ipairs(parsed.rows) do
        local r = row.reminder
        if r and r.encounterID == encounter.id and (viewAll or Notes.Matches(r.tag, me, S.ignoreEveryone)) then
            local start = r.time < 0 and 0 or data.starts[r.phase]
            if start then
                local colour = colours[(r.tag:match("%S+") or ""):lower()]
                data.reminders[#data.reminders + 1] = { row = row, reminder = r, at = start + r.time,
                    colour = colour and { colour.r, colour.g, colour.b } or AIR }
                length = math.max(length, start + r.time + TAIL)
            else
                data.unplaced = data.unplaced + 1
            end
        end
    end
    table.sort(data.reminders, function(a, b) return a.at < b.at end)
    data.length = length

    local key = entry.kind .. entry.id .. ":" .. encounter.id
    if key ~= bossKey then
        bossKey = key
        pps = math.max(MIN_PPS, math.min(MAX_PPS, VIEW_WIDTH / (MIN_LENGTH + PRE_PULL)))
        x0 = -PRE_PULL
    end
    Clamp()
end

local function Place(frame, x, y)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", view, "TOPLEFT", x, -y)
end

local function NewTick()
    local tick = { line = view:CreateTexture(nil, "BORDER"), label = Label(view, UI.SMALL_SIZE - 1, MUTE) }
    tick.line:SetColorTexture(TICK_COLOUR[1], TICK_COLOUR[2], TICK_COLOUR[3])
    tick.line:SetWidth(1)
    return tick
end

local function DrawTicks()
    local step = TICK_STEPS[#TICK_STEPS]
    for i = #TICK_STEPS, 1, -1 do
        if TICK_STEPS[i] * pps >= TICK_MIN_PIXELS then step = TICK_STEPS[i] end
    end
    local used = 0
    for s = math.ceil(x0 / step) * step, Seconds(VIEW_WIDTH), step do
        used = used + 1
        ticks[used] = ticks[used] or NewTick()
        local tick, x = ticks[used], X(s)
        tick.line:ClearAllPoints()
        tick.line:SetPoint("TOPLEFT", view, "TOPLEFT", x, -FLAG_HEIGHT)
        tick.line:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", x, 0)
        tick.label:ClearAllPoints()
        tick.label:SetPoint("TOPLEFT", view, "TOPLEFT", x + 4, -FLAG_HEIGHT - 3)
        tick.label:SetText(Clock(s))
        tick.line:Show()
        tick.label:Show()
    end
    for i = used + 1, #ticks do
        ticks[i].line:Hide()
        ticks[i].label:Hide()
    end
end

local OnCastDown, OnFlagDown, OnIconDown, OnRowLabelClick, OnRowLabelDouble

local function NewRowLabel()
    local label = CreateFrame("Button", nil, labels)
    label:SetSize(LABEL_COL, ROW_HEIGHT)
    label:RegisterForClicks("LeftButtonUp", "MiddleButtonUp")
    label.icon = label:CreateTexture(nil, "ARTWORK")
    label.icon:SetSize(ROW_ICON, ROW_ICON)
    label.icon:SetPoint("LEFT", 8, 0)
    label.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    label.toggle = UI.Toggle(label, function(shown)
        hidden[bossKey .. label.row.key] = not shown or nil
        page.Draw()
    end)
    label.toggle:SetPoint("RIGHT", -8, 0)
    RT.Tooltip(label.toggle, TEXT.ROW_TIP)
    label.name = Label(label, UI.SMALL_SIZE + 1, INK)
    label.name:SetPoint("LEFT", label.icon, "RIGHT", GAP, 0)
    label.name:SetPoint("RIGHT", label.toggle, "LEFT", -GAP, 0)
    label.name:SetJustifyV("MIDDLE")
    label.name:SetWordWrap(false)
    label:SetScript("OnClick", OnRowLabelClick)
    label:SetScript("OnDoubleClick", OnRowLabelDouble)
    return label
end

local function NewBand()
    local band = view:CreateTexture(nil, "BACKGROUND", nil, 1)
    band:SetColorTexture(BAND[1], BAND[2], BAND[3], BAND[4])
    band:SetSize(VIEW_WIDTH, ROW_HEIGHT)
    return band
end

local function DrawRows()
    for i, row in ipairs(data.rows) do
        rowLabels[i] = rowLabels[i] or NewRowLabel()
        bands[i] = bands[i] or NewBand()
        local label, off = rowLabels[i], hidden[bossKey .. row.key]
        label.row = row
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", 0, -RowY(i))
        if row.spellID then
            label.icon:SetTexture(C_Spell.GetSpellTexture(row.spellID))
        else
            label.icon:SetColorTexture(row.colour[1], row.colour[2], row.colour[3])
        end
        label.name:SetText(row.name)
        label.name:SetTextColor(unpack(off and MUTE or INK))
        label.toggle:SetValue(not off)
        label:Show()
        bands[i]:ClearAllPoints()
        bands[i]:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -RowY(i))
        bands[i]:Show()
    end
    for i = #data.rows + 1, #rowLabels do rowLabels[i]:Hide() end
    for i = #data.rows + 1, #bands do bands[i]:Hide() end
    addRowButton:ClearAllPoints()
    addRowButton:SetPoint("TOPLEFT", 8, -RowY(#data.rows + 1))
    addRowButton:SetShown(editing)
end

local function NewCast()
    local cast = CreateFrame("Button", nil, view)
    cast:SetHeight(ROW_HEIGHT - CAST_INSET * 2)
    cast.fill = cast:CreateTexture(nil, "ARTWORK")
    cast.fill:SetAllPoints()
    cast:SetScript("OnMouseDown", OnCastDown)
    return cast
end

local function DrawCasts()
    local used = 0
    for i, row in ipairs(data.rows) do
        if not hidden[bossKey .. row.key] then
            for _, info in ipairs(row.casts) do
                local start = data.starts[info.phase]
                if start then
                    used = used + 1
                    casts[used] = casts[used] or NewCast()
                    local cast = casts[used]
                    cast.row, cast.info, cast.at = row, info, start + info.time
                    cast.fill:SetColorTexture(row.colour[1], row.colour[2], row.colour[3])
                    cast:SetWidth(math.max(CAST_MIN, info.dur * pps))
                    Place(cast, X(cast.at), RowY(i) + CAST_INSET)
                    RT.Tooltip(cast, row.name, TEXT.CAST_TIP:format(Clock(cast.at), info.dur))
                    cast:Show()
                end
            end
        end
    end
    for i = used + 1, #casts do casts[i]:Hide() end
end

local function NewFlag()
    local flag = CreateFrame("Button", nil, view)
    flag:SetHeight(FLAG_HEIGHT - 4)
    flag:SetFrameLevel(view:GetFrameLevel() + FLAG_LEVEL)
    flag.fill = flag:CreateTexture(nil, "BACKGROUND")
    flag.fill:SetAllPoints()
    flag.text = Label(flag, UI.SMALL_SIZE, STUDIO)
    flag.text:SetPoint("LEFT", 6, 0)
    flag.line = view:CreateTexture(nil, "ARTWORK")
    flag.line:SetWidth(2)
    flag:SetScript("OnMouseDown", OnFlagDown)
    return flag
end

local function DrawFlags()
    local order = {}
    for phase in pairs(data.starts) do order[#order + 1] = phase end
    table.sort(order)
    data.order = order
    for i, phase in ipairs(order) do
        flags[i] = flags[i] or NewFlag()
        local flag, at = flags[i], data.starts[phase]
        local colour = phase == 1 and PULL_COLOUR or PHASE_COLOUR
        flag.phase = phase
        flag.fill:SetColorTexture(colour[1], colour[2], colour[3])
        flag.text:SetText(phase == 1 and TEXT.PULL or TEXT.PHASE_AT:format(phase, Clock(at)))
        flag:SetWidth(flag.text:GetStringWidth() + 12)
        Place(flag, X(at) + 2, 2)
        flag.line:SetColorTexture(colour[1], colour[2], colour[3], 0.85)
        flag.line:ClearAllPoints()
        flag.line:SetPoint("TOPLEFT", view, "TOPLEFT", X(at), 0)
        flag.line:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", X(at), 0)
        flag:Show()
        flag.line:Show()
    end
    for i = #order + 1, #flags do
        flags[i]:Hide()
        flags[i].line:Hide()
    end
end

local function NewIcon()
    local icon = CreateFrame("Button", nil, view, "BackdropTemplate")
    icon:SetSize(ICON, ICON)
    icon:SetFrameLevel(view:GetFrameLevel() + REMINDER_LEVEL)
    icon.flat = true
    Paint(icon, STUDIO, { 0, 0, 0 })
    icon.art = icon:CreateTexture(nil, "ARTWORK")
    icon.art:SetPoint("TOPLEFT", 1, -1)
    icon.art:SetPoint("BOTTOMRIGHT", -1, 1)
    icon.text = Label(icon, UI.SMALL_SIZE - 1, STUDIO)
    icon.text:SetPoint("CENTER")
    icon:SetScript("OnMouseDown", OnIconDown)
    return icon
end

local function DrawReminders()
    local top = RemindersTop()
    local maxLanes = math.max(1, math.floor((VIEW_HEIGHT - top) / LANE_STEP))
    local ends = {}
    for i, item in ipairs(data.reminders) do
        icons[i] = icons[i] or NewIcon()
        local icon, r, x = icons[i], item.reminder, X(item.at)
        local lane = 1
        while lane < maxLanes and ends[lane] and ends[lane] > x - ICON / 2 do lane = lane + 1 end
        ends[lane] = x + ICON / 2 + 2
        icon.item = item
        if r.spellID then
            icon.art:SetTexture(C_Spell.GetSpellTexture(r.spellID))
            icon.art:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
            icon.text:SetText("")
        else
            icon.art:SetColorTexture(item.colour[1], item.colour[2], item.colour[3])
            icon.art:SetTexCoord(0, 1, 0, 1)
            icon.text:SetText(((r.text or ""):gsub("{.-}", ""):gsub("%s", ""):sub(1, 2)))
        end
        Place(icon, x - ICON / 2, top + (lane - 1) * LANE_STEP)
        RT.Tooltip(icon, r.text or (r.spellID and SpellName(r.spellID)) or "",
            TEXT.REMINDER_TIP:format(r.tag, r.phase, Clock(r.time), Clock(item.at)))
        icon:Show()
    end
    for i = #data.reminders + 1, #icons do icons[i]:Hide() end
    separator:ClearAllPoints()
    separator:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -(top - LANES_GAP / 2))
    headReminders:ClearAllPoints()
    headReminders:SetPoint("TOPLEFT", 8, -(top + 6))
    badge.text:SetText(TEXT.UNPLACED:format(data.unplaced))
    badge:SetWidth(badge.text:GetStringWidth() + 12)
    badge:ClearAllPoints()
    badge:SetPoint("TOPRIGHT", view, "TOPRIGHT", -6, -top)
    badge:SetShown(data.unplaced > 0)
end

function Draw()
    if not data or not data.encounterID then return end
    DrawTicks()
    DrawRows()
    DrawCasts()
    DrawFlags()
    DrawReminders()
end

local function StartDrag(kind, frame, extra)
    drag = extra or {}
    drag.kind, drag.frame, drag.startX, drag.moved = kind, frame, CursorX(), false
    drag.button = kind == "pan" and "RightButton" or "LeftButton"
    if kind == "pan" then drag.x0 = x0 end
end

local function FillCooldowns(class)
    wipe(popup.cooldowns)
    for _, cooldown in ipairs(COOLDOWNS) do
        if not class or cooldown[1] == class then popup.cooldowns[#popup.cooldowns + 1] = cooldown[2] end
    end
    popup.cooldown:SetLabel(TEXT.PICK_COOLDOWN)
end

local function FillPlayers()
    wipe(popup.players)
    wipe(popup.classOf)
    local units = { "player" }
    if IsInRaid() then
        units[1] = nil
        for i = 1, GetNumGroupMembers() do units[i] = "raid" .. i end
    else
        for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
    end
    for _, unit in ipairs(units) do
        local name = UnitName(unit)
        if name then
            popup.players[#popup.players + 1] = name
            popup.classOf[name] = select(2, UnitClass(unit))
        end
    end
    table.sort(popup.players)
    popup.player:SetLabel(TEXT.PICK_PLAYER)
    FillCooldowns()
end

local function ShowPopup(row, defaults, title)
    popup.note = CurrentSet()
    popup.base = popup.note.text
    popup.line = row and row.line
    popup.title:SetText(row and TEXT.EDIT_TITLE or title or TEXT.ADD_TITLE)
    FillPlayers()
    popup.save:SetLabel(row and TEXT.SAVE or TEXT.ADD)
    popup.delete:SetShown(row ~= nil)
    local fields = row and row.fields or defaults
    for i = 1, #popup.boxes do
        popup.boxes[i]:SetText(fields[popup.boxes[i].key] or "")
    end
    popup:Show()
end

local function Unchanged()
    local note = CurrentSet()
    if note and note == popup.note and note.text == popup.base then return note end
    popup:Hide()
    RT.Print(TEXT.CHANGED)
end

local function ApplyPopup()
    local note = Unchanged()
    if not note then return end
    local text, line = note.text, popup.line
    if not line then text, line = Notes.AddReminder(text, data.encounterID) end
    local values = {}
    for i = 1, #popup.boxes do values[popup.boxes[i].key] = strtrim(popup.boxes[i]:GetText()) end
    if values.text == "" and values.spellid == "" then values.text = TEXT.FALLBACK end
    if values.ph == "1" then values.ph = "" end
    if not tonumber(values.time) then values.time = "0" end
    for key, value in pairs(values) do text = Notes.SetField(text, line, key, value) end
    popup:Hide()
    SaveText(text)
end

local function DeletePopup()
    local note = Unchanged()
    if not note then return end
    popup:Hide()
    if popup.line then SaveText(Notes.RemoveLine(note.text, popup.line)) end
end

function OnCastDown(self, button)
    if button == "RightButton" then return StartDrag("pan") end
    if not editing then
        if button == "LeftButton" and not data.readOnly then
            local info = self.info
            ShowPopup(nil, { ph = info.phase ~= 1 and tostring(info.phase) or "", time = tostring(info.time),
                tag = viewAll and "everyone" or UnitName("player"), text = self.row.name },
                TEXT.ASSIGN_TITLE:format(self.row.name))
        end
        return
    end
    if button == "MiddleButton" then return SaveText(Notes.RemoveLine(data.note.text, self.info.line)) end
    local fromRight = self:GetRight() - GetCursorPosition() / view:GetEffectiveScale()
    StartDrag(fromRight < math.min(EDGE_GRAB, self:GetWidth() / 3) and "length" or "cast", self, { width = self:GetWidth(), x = X(self.at) })
end

function OnFlagDown(self, button)
    if button == "RightButton" then return StartDrag("pan") end
    if not editing or self.phase == 1 then return end
    if button == "MiddleButton" then
        return SaveText(Notes.RemoveLine(data.note.text, data.timings.phases[self.phase].line))
    end
    StartDrag("phase", self, { phase = self.phase })
end

function OnIconDown(self, button)
    if button == "RightButton" then return StartDrag("pan") end
    local row = self.item.row
    if button == "MiddleButton" then return SaveText(Notes.RemoveLine(data.note.text, row.line)) end
    StartDrag("reminder", self, { copy = IsAltKeyDown(), x = X(self.item.at), y = select(5, self:GetPoint()) })
end

function OnRowLabelClick(self, button)
    if button ~= "MiddleButton" or not editing or self.row.spellID then return end
    local lines = {}
    if self.row.line then lines[#lines + 1] = self.row.line end
    for _, info in ipairs(self.row.casts) do lines[#lines + 1] = info.line end
    table.sort(lines, function(a, b) return a > b end)
    local text = data.note.text
    for _, line in ipairs(lines) do text = Notes.RemoveLine(text, line) end
    SaveText(text)
end

function OnRowLabelDouble(self)
    if not editing then return end
    renamer.row = self.row
    renamer:ClearAllPoints()
    renamer:SetPoint("LEFT", self, "LEFT", 4, 0)
    renamer.box:SetText(self.row.name)
    renamer:Show()
    renamer.box:SetFocus()
    renamer.box:HighlightText()
end

local function Rename()
    local row, name = renamer.row, strtrim(renamer.box:GetText())
    renamer:Hide()
    if name == "" or name == row.name then return end
    local line = Notes.RowLine(row.key, name)
    SaveText(row.line and Notes.SetLine(data.note.text, row.line, line) or (Notes.InsertLine(data.note.text, line, data.encounterID)))
end

local function AddRow()
    local top = 0
    for _, row in ipairs(data.rows) do
        top = math.max(top, tonumber(row.key:match("^c(%d+)$")) or 0)
    end
    SaveText((Notes.InsertLine(data.note.text, Notes.RowLine("c" .. (top + 1), TEXT.NEW_ROW), data.encounterID)))
end

local function UseBuiltIn()
    local text = data.note.text
    for _, cast in ipairs(Notes.BuiltIn(data.encounterID)) do
        text = (Notes.InsertLine(text, Notes.CastLine(cast.row, cast.phase, cast.time, NEW_CAST_DUR), data.encounterID))
    end
    SaveText(text)
end

local function AddPhase()
    local last, at = 1, 0
    for phase, start in pairs(data.starts) do
        if phase > last then last, at = phase, start end
    end
    SaveText((Notes.InsertLine(data.note.text, Notes.PhaseLine(last + 1, at + NEW_PHASE_GAP), data.encounterID)))
end

local function Move(x)
    local dx = x - drag.startX
    if math.abs(dx) > DRAG_THRESHOLD then drag.moved = true end
    if drag.kind == "pan" then
        x0 = drag.x0 - dx / pps
        Clamp()
        Draw()
    elseif not drag.moved then
        return
    elseif drag.kind == "phase" then
        local before, after = 0, data.length
        for phase, at in pairs(data.starts) do
            if phase < drag.phase then before = math.max(before, at + MIN_PHASE_GAP) end
            if phase > drag.phase then after = math.min(after, at - MIN_PHASE_GAP) end
        end
        data.starts[drag.phase] = math.max(before, math.min(after, Round(Seconds(x))))
        Draw()
    elseif drag.kind == "length" then
        drag.frame:SetWidth(math.max(CAST_MIN, drag.width + dx))
    elseif drag.kind == "cast" then
        drag.frame:SetPoint("TOPLEFT", view, "TOPLEFT", drag.x + dx, select(5, drag.frame:GetPoint()))
    elseif drag.kind == "reminder" then
        drag.frame:SetPoint("TOPLEFT", view, "TOPLEFT", drag.x - ICON / 2 + dx, drag.y)
    end
end

local function EndDrag(x)
    local d = drag
    drag = nil
    local dx = x - d.startX
    if d.kind == "reminder" and not d.moved then
        if not d.copy and not data.readOnly then ShowPopup(d.frame.item.row) end
        return
    end
    if d.kind == "pan" or not d.moved then return end
    local text = data.note.text
    if d.kind == "phase" then
        SaveText(Notes.SetLine(text, data.timings.phases[d.phase].line, Notes.PhaseLine(d.phase, data.starts[d.phase])))
    elseif d.kind == "length" then
        local info = d.frame.info
        local dur = math.max(1, Round(info.dur + dx / pps))
        SaveText(Notes.SetLine(text, info.line, Notes.CastLine(d.frame.row.key, info.phase, info.time, dur)))
    elseif d.kind == "cast" then
        local info = d.frame.info
        local phase, time = PhaseAt(math.max(0, Round(d.frame.at + dx / pps)))
        SaveText(Notes.SetLine(text, info.line, Notes.CastLine(d.frame.row.key, phase, time, info.dur)))
    elseif d.kind == "reminder" then
        local item = d.frame.item
        local at = Round(item.at + dx / pps)
        local phase, time = 1, at
        if at >= 0 then phase, time = PhaseAt(at) end
        local fields = {}
        for key, value in pairs(item.row.fields) do fields[key] = value end
        fields.time, fields.ph = tostring(time), phase > 1 and tostring(phase) or nil
        local line = Notes.Line(fields)
        SaveText(d.copy and (Notes.InsertLine(text, line, data.encounterID)) or Notes.SetLine(text, item.row.line, line))
    end
end

local function OnDoubleClick()
    if not data or not data.encounterID or data.readOnly then return end
    local y, s = CursorY(), Round(Seconds(CursorX()))
    if editing then
        local index = math.floor((y - RowY(1)) / (ROW_HEIGHT + ROW_GAP)) + 1
        local row = data.rows[index]
        if row and y >= RowY(1) then
            local phase, time = PhaseAt(math.max(0, s))
            SaveText((Notes.InsertLine(data.note.text, Notes.CastLine(row.key, phase, time, NEW_CAST_DUR), data.encounterID)))
        end
    elseif y >= RemindersTop() - LANES_GAP then
        local phase, time = 1, s
        if s >= 0 then phase, time = PhaseAt(s) end
        ShowPopup(nil, { ph = phase ~= 1 and tostring(phase) or "", time = tostring(time),
            tag = viewAll and "everyone" or UnitName("player") })
    end
end

local function OnWheel(_, delta)
    if not data or not data.encounterID then return end
    local x = CursorX()
    local s = Seconds(x)
    pps = math.max(MIN_PPS, math.min(MAX_PPS, pps * (delta > 0 and ZOOM or 1 / ZOOM)))
    x0 = s - x / pps
    Clamp()
    Draw()
end

local function StopFollowing()
    simStart = nil
    playhead:Hide()
end

local function OnUpdate()
    if not data or not data.encounterID then return end
    local x = CursorX()
    local over = view:IsMouseOver() and not drag
    cursorLine:SetShown(over)
    cursorTime:SetShown(over)
    if over then
        cursorLine:SetPoint("TOPLEFT", view, "TOPLEFT", x, 0)
        cursorTime.text:SetText(Clock(Round(Seconds(x))))
    end
    if drag then
        if IsMouseButtonDown(drag.button) then Move(x) else EndDrag(x) end
    end
    if simStart then
        local now = simFrom + GetTime() - simStart
        if not Engine.IsTesting() or now > data.length then
            StopFollowing()
            return
        end
        if X(now) > VIEW_WIDTH - FOLLOW_MARGIN then
            x0 = now - FOLLOW_MARGIN / pps
            Clamp()
            Draw()
        end
        playhead:SetPoint("TOPLEFT", view, "TOPLEFT", X(now), 0)
        playhead:Show()
    end
end

local function Buttons()
    local testing = Engine.IsTesting()
    viewButton:SetLabel(viewAll and TEXT.ALL or TEXT.MINE)
    editButton:SetLabel(editing and TEXT.DONE or TEXT.EDIT)
    simButton:SetLabel(testing and TEXT.SIM_STOP or TEXT.SIM)
    sendButton:SetShown(data ~= nil and data.entry.kind == "shared")
    editButton:SetShown(data ~= nil and not data.readOnly)
    phaseButton:SetShown(editing and data ~= nil and data.encounterID ~= nil)
    phaseButton.builtIn:SetShown(phaseButton:IsShown() and #data.timings.casts == 0 and Notes.BuiltIn(data.encounterID) ~= nil)
    hint:SetText(editing and TEXT.HINT_EDIT or TEXT.HINT_VIEW)
end

local function Render()
    if not page or not page:IsShown() then return end
    ListSets()
    Collect()
    wipe(setLabels)
    local seen = {}
    for i, entry in ipairs(sets) do
        local note = entry.kind == "received" and ReceivedNote() or Store.Get(entry.kind, entry.id)
        local label = note.name .. (entry.kind == "personal" and TEXT.MINE_SUFFIX or "")
        if seen[label] then label = label .. " (" .. i .. ")" end
        seen[label] = true
        setLabels[i] = label
    end
    setDropdown:SetValue(setLabels[setIndex] or "")
    wipe(bossNames)
    for i, name in ipairs(data and data.bossNames or {}) do bossNames[i] = name end
    bossDropdown:SetValue(bossNames[bossIndex] or "")
    setDropdown:SetShown(#sets > 0)
    bossDropdown:SetShown(data ~= nil and #data.bossNames > 0)
    local ready = data ~= nil and data.encounterID ~= nil
    box:SetShown(ready)
    hint:SetShown(ready)
    message:SetShown(not ready)
    message:SetText(data and TEXT.NO_BOSS or TEXT.NO_SETS)
    renamer:Hide()
    Buttons()
    Draw()
end

local function OnSimulate()
    if Engine.IsTesting() then
        Engine.Stop()
        return
    end
    if not data or not data.encounterID then return end
    local list = {}
    for _, item in ipairs(data.reminders) do list[#list + 1] = item.reminder end
    simFrom = math.max(0, Round(x0))
    if Engine.Simulate(list, data.starts, simFrom) then
        simStart = GetTime()
    else
        RT.Print(TEXT.NOTHING)
    end
    Buttons()
end

local function OnSend()
    if not data then return end
    Store.Load("shared", data.entry.id)
    Comms.Send(data.note.text)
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
    popup.boxes, popup.box = {}, {}
    local cell = (POPUP_WIDTH - PAD * 2 - GAP * 3) / 4
    local top = -(PAD + UI.TITLE_SIZE + GAP * 2)
    popup.players, popup.classOf, popup.cooldowns = {}, {}, {}
    popup.player = UI.Dropdown(popup, popup.players, TEXT.PICK_PLAYER, function(name)
        popup.box.tag:SetText(name)
        FillCooldowns(popup.classOf[name])
    end)
    popup.cooldown = UI.Dropdown(popup, popup.cooldowns, TEXT.PICK_COOLDOWN, function(name)
        for _, cooldown in ipairs(COOLDOWNS) do
            if cooldown[2] == name then popup.box.spellid:SetText(cooldown[3]) end
        end
    end)
    for i, pick in ipairs({ { popup.player, TEXT.PLAYER }, { popup.cooldown, TEXT.COOLDOWN } }) do
        local x = PAD + (i - 1) * 2 * (cell + GAP)
        local label = Label(popup, UI.SMALL_SIZE, MUTE)
        label:SetPoint("TOPLEFT", x, top)
        label:SetText(pick[2])
        pick[1]:SetPoint("TOPLEFT", x, top - 16)
        pick[1]:SetWidth(cell * 2 + GAP)
    end
    local column, line = 0, 1
    for i = 1, #FIELDS do
        local field = FIELDS[i]
        local span = field.span or 1
        if column + span > 4 then column, line = 0, line + 1 end
        local x = PAD + column * (cell + GAP)
        local y = -(PAD + UI.TITLE_SIZE + GAP * 2 + line * FIELD_HEIGHT)
        local label = Label(popup, UI.SMALL_SIZE, MUTE)
        label:SetPoint("TOPLEFT", x, y)
        label:SetText(field.label)
        local well = Well(popup)
        well:SetPoint("TOPLEFT", x, y - 16)
        well:SetWidth(cell * span + GAP * (span - 1))
        well.box.key = field.key
        well.box:SetScript("OnEnterPressed", ApplyPopup)
        well.box:SetScript("OnEscapePressed", function() popup:Hide() end)
        well.box:SetScript("OnTabPressed", function() popup.boxes[i % #FIELDS + 1]:SetFocus() end)
        popup.boxes[i] = well.box
        popup.box[field.key] = well.box
        column = column + span
    end
    popup.save = Button(popup, TEXT.SAVE, true, ApplyPopup)
    popup.save:SetPoint("BOTTOMLEFT", PAD, PAD)
    local cancel = Button(popup, TEXT.CANCEL, false, function() popup:Hide() end)
    cancel:SetPoint("LEFT", popup.save, "RIGHT", GAP, 0)
    popup.delete = Button(popup, TEXT.DELETE, false, DeletePopup)
    popup.delete:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    popup:Hide()
end

local function Heading(text, y)
    local head = Label(labels, UI.SMALL_SIZE - 1, MUTE)
    head:SetPoint("TOPLEFT", 8, -y)
    head:SetText(text)
    return head
end

local function BuildToolbar()
    setDropdown = UI.Dropdown(page, setLabels, TEXT.NONE, function(value)
        for i, label in ipairs(setLabels) do
            if label == value then setIndex = i end
        end
        picked, bossIndex = true, 1
        popup:Hide()
        Render()
    end)
    setDropdown:SetWidth(DROPDOWN_WIDTH)
    setDropdown:SetPoint("TOPLEFT", PAD, -TOOLBAR_TOP)
    bossDropdown = UI.Dropdown(page, bossNames, TEXT.NONE, function(value)
        for i, name in ipairs(bossNames) do
            if name == value then bossIndex = i end
        end
        popup:Hide()
        Render()
    end)
    bossDropdown:SetWidth(DROPDOWN_WIDTH * 0.75)
    bossDropdown:SetPoint("LEFT", setDropdown, "RIGHT", GAP, 0)
    viewButton = Button(page, TEXT.MINE, false, function()
        viewAll = not viewAll
        Render()
    end)
    viewButton:SetPoint("LEFT", bossDropdown, "RIGHT", GAP, 0)
    sendButton = Button(page, TEXT.SEND, true, OnSend)
    sendButton:SetPoint("TOPRIGHT", -PAD, -TOOLBAR_TOP)
    simButton = Button(page, TEXT.SIM, false, OnSimulate)
    simButton:SetPoint("RIGHT", sendButton, "LEFT", -GAP, 0)
    editButton = Button(page, TEXT.EDIT, true, function()
        editing = not editing
        Render()
    end)
    editButton:SetPoint("RIGHT", simButton, "LEFT", -GAP, 0)
    phaseButton = Button(page, TEXT.ADD_PHASE, false, AddPhase)
    phaseButton:SetPoint("RIGHT", editButton, "LEFT", -GAP, 0)
    phaseButton.builtIn = Button(page, TEXT.BUILT_IN, false, UseBuiltIn)
    phaseButton.builtIn:SetPoint("RIGHT", phaseButton, "LEFT", -GAP, 0)
end

local function BuildBox()
    box = CreateFrame("Frame", nil, page, "BackdropTemplate")
    box:SetPoint("TOPLEFT", PAD, -BOX_TOP)
    box:SetSize(LABEL_COL + VIEW_WIDTH + 2, VIEW_HEIGHT + 2)
    Paint(box, STUDIO, { 0, 0, 0 })
    labels = CreateFrame("Frame", nil, box, "BackdropTemplate")
    labels:SetPoint("TOPLEFT", 1, -1)
    labels:SetSize(LABEL_COL, VIEW_HEIGHT)
    labels:SetClipsChildren(true)
    Paint(labels, PANEL2, RULE)
    view = CreateFrame("Button", nil, box)
    view:SetPoint("TOPLEFT", LABEL_COL + 1, -1)
    view:SetSize(VIEW_WIDTH, VIEW_HEIGHT)
    view:SetClipsChildren(true)
    view:RegisterForClicks("LeftButtonUp")
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseDown", function(_, button)
        if button == "RightButton" then StartDrag("pan") end
    end)
    view:SetScript("OnDoubleClick", OnDoubleClick)
    view:SetScript("OnMouseWheel", OnWheel)
    view:SetScript("OnUpdate", OnUpdate)

    separator = view:CreateTexture(nil, "BORDER")
    separator:SetSize(VIEW_WIDTH, 1)
    separator:SetColorTexture(RULE[1], RULE[2], RULE[3])
    Heading(TEXT.PHASES, 6)
    Heading(TEXT.ABILITIES, FLAG_HEIGHT + 4)
    headReminders = Heading(TEXT.REMINDERS, 0)
    addRowButton = Button(labels, TEXT.ADD_ROW, false, AddRow)
    addRowButton:SetHeight(ROW_HEIGHT - 2)
end

local function BuildOverlay()
    overlay = CreateFrame("Frame", nil, view)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(view:GetFrameLevel() + OVERLAY_LEVEL)
    cursorLine = overlay:CreateTexture(nil, "OVERLAY")
    cursorLine:SetSize(1, VIEW_HEIGHT)
    cursorLine:SetColorTexture(INK[1], INK[2], INK[3])
    cursorTime = CreateFrame("Frame", nil, overlay, "BackdropTemplate")
    cursorTime:SetSize(48, 18)
    cursorTime:SetPoint("BOTTOM", cursorLine, "BOTTOM", 0, 4)
    cursorTime.flat = true
    Paint(cursorTime, { 0, 0, 0 }, RULE)
    cursorTime.text = Label(cursorTime, UI.SMALL_SIZE, INK)
    cursorTime.text:SetPoint("CENTER")
    playhead = overlay:CreateTexture(nil, "OVERLAY")
    playhead:SetSize(4, VIEW_HEIGHT)
    playhead:SetColorTexture(PLAYHEAD_COLOUR[1], PLAYHEAD_COLOUR[2], PLAYHEAD_COLOUR[3])
    playhead:Hide()
    badge = CreateFrame("Frame", nil, overlay, "BackdropTemplate")
    badge:SetHeight(18)
    badge.flat = true
    Paint(badge, { 0.3, 0.1, 0.11 }, UI.BAD)
    badge.text = Label(badge, UI.SMALL_SIZE, INK)
    badge.text:SetPoint("CENTER")
    badge:EnableMouse(true)
    RT.Tooltip(badge, TEXT.UNPLACED_TIP)
end

local function Build(parent)
    page = parent
    page.Draw = Draw
    BuildToolbar()
    BuildBox()
    BuildOverlay()

    renamer = Well(labels)
    renamer:SetSize(LABEL_COL - 8, ROW_HEIGHT)
    renamer:SetFrameLevel(labels:GetFrameLevel() + OVERLAY_LEVEL)
    renamer.box:SetScript("OnEnterPressed", Rename)
    renamer.box:SetScript("OnEscapePressed", function() renamer:Hide() end)
    renamer:Hide()

    message = Label(page, UI.BODY_SIZE, MUTE)
    message:SetPoint("TOPLEFT", PAD, -BOX_TOP)
    hint = Label(page, UI.SMALL_SIZE, MUTE)
    hint:SetPoint("BOTTOMLEFT", PAD, PAD)

    BuildPopup()
end

RT.Timeline = {}

function RT.Timeline.Show(kind, id)
    ListSets()
    for i = 1, #sets do
        if sets[i].kind == kind and sets[i].id == id then setIndex, picked, bossIndex = i, true, 1 end
    end
    RT.Window.Open("timeline")
end

RT.Window.AddPage("timeline", "Timeline", {
    lead = LEAD,
    Build = Build,
    Show = function()
        local loaded = Store.LoadedID("shared")
        ListSets()
        if not picked then
            for i = 1, #sets do
                if sets[i].kind == "received" or (sets[i].kind == "shared" and sets[i].id == loaded) then setIndex = i end
            end
        end
        Render()
    end,
    Hide = function()
        popup:Hide()
        renamer:Hide()
        drag = nil
    end,
})
RT.Listen("NotesChanged", function()
    drag = nil
    Render()
end)
RT.Listen("TestEnded", function()
    if not page then return end
    StopFollowing()
    Render()
end)
