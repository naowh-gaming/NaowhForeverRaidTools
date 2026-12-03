-- Notes.lua: turns reminder note text into reminders and boss timings, edits single lines of it, and decides which reminders are meant for a player.
local _, RT = ...

local Notes = {}
RT.Notes = Notes

local DISPLAYS = { text = "Text", bar = "Bar", icon = "Icon", circle = "Circle" }
local KEY_ORDER = { "time", "ph", "tag", "spellid", "text", "DisplayType", "dur", "TTS", "TTSTimer", "countdown",
    "sound", "glowunit", "colors", "bossSpell" }
local MAX_LINES = 600
local NEW_REMINDER = "time:0;tag:everyone;text:New reminder;"

local PROBLEM_TIME = "Time must be a number of seconds."
local PROBLEM_TAG = "Needs a tag: who is this for?"
local PROBLEM_WHAT = "Needs a spell ID or some text."
local PROBLEM_BOSS = "No boss yet: fill in the boss ID above."

local known = {}
for i = 1, #KEY_ORDER do known[KEY_ORDER[i]] = true end

local function Trim(s)
    return (s:match("^%s*(.-)%s*$"))
end

local function Fields(line)
    local fields = {}
    for part in line:gmatch("[^;]+") do
        local key, value = part:match("^%s*([%w_]+)%s*:%s*(.-)%s*$")
        if key then fields[key] = value end
    end
    return fields
end

local function Words(s)
    local list = {}
    for word in s:gmatch("[^%s:]+") do list[#list + 1] = word end
    return list
end

local function Colour(s)
    local parts = {}
    for n in s:gmatch("[^%s:]+") do parts[#parts + 1] = tonumber(n) end
    if #parts < 3 then return nil end
    return { r = parts[1], g = parts[2], b = parts[3], a = parts[4] or 1 }
end

local function Speech(value)
    if value == nil or value == "" then return nil end
    local lower = value:lower()
    if lower == "true" then return true end
    if lower == "false" then return false end
    return value
end

local function Reminder(fields, encounterID)
    local time = tonumber(fields.time)
    if not time then return nil, PROBLEM_TIME end
    if not fields.tag or fields.tag == "" then return nil, PROBLEM_TAG end
    local spellID = tonumber(fields.spellid)
    local text = fields.text
    if text == "" then text = nil end
    if not (spellID or text) then return nil, PROBLEM_WHAT end
    if not encounterID then return nil, PROBLEM_BOSS end

    local dur = tonumber(fields.dur)
    if dur and time > 0 and dur > time then dur = time end
    return {
        encounterID = encounterID,
        time = time,
        phase = time < 0 and 1 or tonumber(fields.ph) or 1,
        tag = fields.tag,
        text = text and text:gsub("||", "|") or nil,
        spellID = spellID,
        dur = dur,
        tts = Speech(fields.TTS),
        ttsTimer = tonumber(fields.TTSTimer),
        countdown = tonumber(fields.countdown),
        sound = fields.sound ~= "" and fields.sound or nil,
        glowUnits = fields.glowunit and Words(fields.glowunit) or nil,
        colour = fields.colors and Colour(fields.colors) or nil,
        display = fields.DisplayType and DISPLAYS[fields.DisplayType:lower()] or nil,
    }
end

local function Split(text)
    local lines = {}
    for raw in ((text or "") .. "\n"):gmatch("(.-)\r?\n") do lines[#lines + 1] = raw end
    if lines[#lines] == "" then lines[#lines] = nil end
    return lines
end

local function Clean(value)
    return Trim((tostring(value):gsub("[;\r\n]", " ")))
end

local function IsHeader(line)
    return line:find("EncounterID:", 1, true) ~= nil
end

function Notes.Header(encounterID, name)
    return ("EncounterID:%d;Name:%s"):format(encounterID, name)
end

function Notes.Line(fields)
    local parts, extra = {}, {}
    for i = 1, #KEY_ORDER do
        local key = KEY_ORDER[i]
        if fields[key] and fields[key] ~= "" then parts[#parts + 1] = key .. ":" .. fields[key] end
    end
    for key, value in pairs(fields) do
        if not known[key] and value ~= "" then extra[#extra + 1] = key .. ":" .. value end
    end
    table.sort(extra)
    for i = 1, #extra do parts[#parts + 1] = extra[i] end
    return table.concat(parts, ";") .. ";"
end

function Notes.SetField(text, line, key, value)
    local lines = Split(text)
    if not lines[line] then return text end
    local fields = Fields(lines[line])
    fields[key] = Clean(value)
    if not fields.time or fields.time == "" then fields.time = "0" end
    lines[line] = Notes.Line(fields)
    return table.concat(lines, "\n")
end

function Notes.SetLine(text, line, value)
    local lines = Split(text)
    if lines[line] then lines[line] = value end
    return table.concat(lines, "\n")
end

function Notes.InsertLine(text, value, encounterID)
    local lines = Split(text)
    local at, inside = #lines + 1, false
    for i = 1, #lines do
        if IsHeader(lines[i]) then
            if inside then
                at = i
                break
            end
            inside = encounterID ~= nil and tonumber(Fields(lines[i]).EncounterID) == encounterID
        end
    end
    table.insert(lines, at, value)
    return table.concat(lines, "\n"), at
end

function Notes.PhaseLine(phase, at)
    return ("phase:%d;at:%d;"):format(phase, at)
end

function Notes.RowLine(key, name)
    return ("row:%s;name:%s;"):format(key, Clean(name))
end

function Notes.CastLine(row, phase, time, dur)
    return ("cast:%s;ph:%d;time:%d;dur:%d;"):format(row, phase, time, dur)
end

function Notes.RemoveLine(text, line)
    local lines = Split(text)
    if lines[line] then table.remove(lines, line) end
    return table.concat(lines, "\n")
end

function Notes.AddReminder(text, encounterID)
    return Notes.InsertLine(text, NEW_REMINDER, encounterID)
end

function Notes.SetHeader(text, encounterID, name)
    local lines = Split(text)
    local header = Notes.Header(tonumber(encounterID) or 0, Clean(name))
    for i = 1, #lines do
        if IsHeader(lines[i]) then
            lines[i] = header
            return table.concat(lines, "\n")
        end
    end
    table.insert(lines, 1, header)
    return table.concat(lines, "\n")
end

function Notes.Sections(text)
    local sections, current = {}, nil
    for _, line in ipairs(Split(text)) do
        if IsHeader(line) or not current then
            current = { fields = IsHeader(line) and Fields(line) or {}, lines = {} }
            sections[#sections + 1] = current
        end
        current.lines[#current.lines + 1] = line
    end
    for i = 1, #sections do sections[i].text = table.concat(sections[i].lines, "\n") end
    return sections
end

function Notes.Parse(text)
    local note = { reminders = {}, rows = {}, assigns = {}, interrupts = {}, lines = {}, problems = {}, encounters = {},
        timings = {} }
    local encounterID, inInterrupts
    local function Timings()
        note.timings[encounterID] = note.timings[encounterID] or { phases = {}, rows = {}, casts = {} }
        return note.timings[encounterID]
    end
    local lines = Split(text)
    for lineNumber = 1, math.min(#lines, MAX_LINES) do
        local line = Trim(lines[lineNumber])
        if line == "intstart" then
            inInterrupts = true
        elseif line == "intend" then
            inInterrupts = nil
        elseif inInterrupts then
            if line ~= "" then note.interrupts[#note.interrupts + 1] = Words(line) end
        elseif IsHeader(line) then
            local fields = Fields(line)
            local id = tonumber(fields.EncounterID)
            encounterID = id and id ~= 0 and id or nil
            note.header = note.header or fields
            if encounterID then
                note.encounters[#note.encounters + 1] = { id = encounterID, name = fields.Name }
            end
        elseif line:find("^invitelist:") then
            local list, positional = line:sub(12), line:find("[,;]") ~= nil
            note.invite = { positional = positional }
            for name in (positional and list .. "," or list):gmatch(positional and "([^,;]*)[,;]" or "%S+") do
                name = Trim(name)
                if positional or name ~= "" then note.invite[#note.invite + 1] = name end
            end
        elseif line:find("^assign:") then
            local fields = Fields(line)
            if fields.tag and fields.tag ~= "" then
                note.assigns[#note.assigns + 1] = { text = fields.assign, tag = fields.tag }
            end
        elseif line:find("^phase:") then
            local fields = Fields(line)
            local phase, at = tonumber(fields.phase), tonumber(fields.at)
            if encounterID and phase and phase > 1 and at then Timings().phases[phase] = { at = at, line = lineNumber } end
        elseif line:find("^row:") then
            local fields = Fields(line)
            if encounterID and fields.row ~= "" then
                local rows = Timings().rows
                rows[#rows + 1] = { key = fields.row, name = fields.name, line = lineNumber }
            end
        elseif line:find("^cast:") then
            local fields = Fields(line)
            local time = tonumber(fields.time)
            if encounterID and fields.cast ~= "" and time then
                local casts = Timings().casts
                casts[#casts + 1] = { row = fields.cast, phase = tonumber(fields.ph) or 1, time = time,
                    dur = tonumber(fields.dur) or 0, line = lineNumber }
            end
        elseif line:find("^time:") then
            local fields = Fields(line)
            local reminder, problem = Reminder(fields, encounterID)
            note.rows[#note.rows + 1] = { line = lineNumber, fields = fields, reminder = reminder, problem = problem }
            if reminder then
                note.reminders[#note.reminders + 1] = reminder
            else
                note.problems[#note.problems + 1] = { line = lineNumber, text = problem }
            end
        elseif line ~= "" then
            note.lines[#note.lines + 1] = line
        end
    end
    return note
end

-- The boss's built-in times (Core/BossTimes.lua) as note casts, or nil when it has none.
function Notes.BuiltIn(encounterID)
    local times = RT.BossTimes[encounterID]
    if not times then return nil end
    local casts = {}
    for i, t in ipairs(times) do casts[i] = { row = tostring(t[1]), phase = t[2], time = t[3], dur = 0 } end
    return casts
end

function Notes.PhaseStarts(timings)
    local starts = { [1] = 0 }
    if timings then
        for phase, info in pairs(timings.phases) do starts[phase] = info.at end
    end
    return starts
end

function Notes.FindMember(roster, name)
    local first, found, count = name:match("^%S+"), nil, 0
    for i = 1, #roster do
        if roster[i].name == name then return roster[i] end
        if roster[i].first == first then found, count = roster[i], count + 1 end
    end
    if count == 1 and not (name:find(" ") and found.name:find(" ")) then return found end
end

function Notes.Matches(tag, me, ignoreEveryone)
    tag = tag:lower()
    if tag:match("^%s*everyone%s*$") then return not ignoreEveryone end
    if me.fullName and (" " .. tag:gsub("%s+", " ") .. " "):find(" " .. me.fullName .. " ", 1, true) then return true end
    for token in tag:gmatch("%S+") do
        if (token == me.name and not me.sharedFirst) or token == me.nickname or token == me.role or token == me.range
            or token == me.group or token == me.specID or token == me.classID
            or (token == "dps" and me.role == "damager") then
            return true
        end
    end
    return false
end

function Notes.Key(reminder)
    return table.concat({ reminder.encounterID, reminder.phase, reminder.time, reminder.tag:lower(),
        reminder.text or "", reminder.spellID or "" }, "\031")
end
