-- Alerts.lua: boss reminders: stored per boss (by encounter ID, or by boss name until the raid data has its encounter), turned into reminders for the players they load for, and read or written as text.
local _, RT = ...

local Alerts = {}
RT.Alerts = Alerts

local TYPES = { text = "Text", bar = "Bar", icon = "Icon" }
local ALERT_TAG = "alert"
local NEW_NAME = "New reminder"
local COPY_SUFFIX = " copy"

local encounterOf = {}
for _, raid in ipairs(RT.RaidData) do
    for _, boss in ipairs(raid.bosses) do
        if boss.encounter > 0 then encounterOf[boss.name] = boss.encounter end
    end
end

local function Trim(s)
    return (s:match("^%s*(.-)%s*$"))
end

local function Clean(value)
    return Trim((tostring(value):gsub("[;\r\n]", " ")))
end

local function Set(text)
    local set = {}
    for word in (text or ""):gmatch("[^,%s]+") do set[word] = true end
    return set
end

local function SetText(set)
    local words = {}
    for word in pairs(set) do words[#words + 1] = word end
    table.sort(words)
    return table.concat(words, ",")
end

local function Colour(text)
    local parts = {}
    for n in (text or ""):gmatch("%S+") do parts[#parts + 1] = tonumber(n) end
    if #parts < 3 then return nil end
    return { r = parts[1], g = parts[2], b = parts[3] }
end

function Alerts.Times(text)
    local times = {}
    for n in (text or ""):gmatch("[^,%s]+") do
        local time = tonumber(n)
        if time and time >= 0 then times[#times + 1] = time end
    end
    table.sort(times)
    return times
end

function Alerts.TimesText(times)
    return table.concat(times, ", ")
end

function Alerts.New()
    return {
        name = NEW_NAME, group = "", enabled = true, encounterID = 0, boss = "",
        type = "Text", text = "", lead = 8,
        phase = 1, times = {},
        tts = true, say = "", ttsTimer = 5, countdown = 0,
        roles = {}, classes = {}, names = "",
    }
end

function Alerts.Line(alert)
    local c = alert.colour
    local parts = {
        "alert:" .. Clean(alert.name),
        "enc:" .. alert.encounterID,
        "boss:" .. Clean(alert.boss or ""),
        "on:" .. (alert.enabled and 1 or 0),
        "group:" .. Clean(alert.group),
        "type:" .. alert.type,
        "text:" .. Clean(alert.text),
        "spell:" .. (alert.spellID or ""),
        "lead:" .. alert.lead,
        "colour:" .. (c and ("%s %s %s"):format(c.r, c.g, c.b) or ""),
        "ph:" .. alert.phase,
        "times:" .. table.concat(alert.times, ","),
        "tts:" .. (alert.tts and 1 or 0),
        "say:" .. Clean(alert.say),
        "ttsat:" .. alert.ttsTimer,
        "count:" .. alert.countdown,
        "roles:" .. SetText(alert.roles),
        "classes:" .. SetText(alert.classes),
        "names:" .. Clean(alert.names),
    }
    return table.concat(parts, ";") .. ";"
end

function Alerts.Parse(line)
    if not line:find("^%s*alert:") then return nil end
    local fields = {}
    for part in line:gmatch("[^;]+") do
        local key, value = part:match("^%s*(%a+)%s*:%s*(.-)%s*$")
        if key then fields[key] = value end
    end
    local alert = Alerts.New()
    alert.name = fields.alert ~= "" and fields.alert or NEW_NAME
    alert.group = fields.group or ""
    alert.enabled = fields.on ~= "0"
    alert.encounterID = tonumber(fields.enc) or 0
    alert.boss = fields.boss or ""
    alert.type = TYPES[(fields.type or ""):lower()] or "Text"
    alert.text = fields.text or ""
    alert.spellID = tonumber(fields.spell)
    alert.lead = tonumber(fields.lead) or alert.lead
    alert.colour = Colour(fields.colour)
    alert.phase = tonumber(fields.ph) or 1
    alert.times = Alerts.Times(fields.times)
    alert.tts = fields.tts ~= "0"
    alert.say = fields.say or ""
    alert.ttsTimer = tonumber(fields.ttsat) or alert.ttsTimer
    alert.countdown = tonumber(fields.count) or 0
    alert.roles = Set(fields.roles)
    alert.classes = Set(fields.classes)
    alert.names = fields.names or ""
    return alert
end

function Alerts.Loads(alert, me)
    if next(alert.roles) then
        local role = me.role == "damager" and "dps" or me.role
        if not (alert.roles[role or ""] or alert.roles[me.range or ""]) then return false end
    end
    if next(alert.classes) and not alert.classes[me.class or ""] then return false end
    if alert.names:find("%S") then
        local found = false
        for name in alert.names:gmatch("[^,%s]+") do
            if name:lower() == me.name or name:lower() == me.nickname then found = true end
        end
        if not found then return false end
    end
    return true
end

function Alerts.Encounter(alert)
    if alert.encounterID ~= 0 then return alert.encounterID end
    return encounterOf[alert.boss or ""] or 0
end

function Alerts.IsFor(alert, boss)
    if alert.boss ~= nil and alert.boss ~= "" then return alert.boss == boss.name end
    return boss.encounter > 0 and alert.encounterID == boss.encounter
end

function Alerts.Reminder(alert, time)
    local text = alert.text ~= "" and alert.text or nil
    if not (text or alert.spellID) then text = alert.name end
    return {
        encounterID = Alerts.Encounter(alert),
        time = time,
        phase = alert.phase,
        tag = ALERT_TAG,
        text = text,
        spellID = alert.spellID,
        dur = alert.lead,
        tts = alert.tts and (alert.say ~= "" and alert.say or true) or false,
        ttsTimer = alert.ttsTimer,
        countdown = alert.countdown,
        colour = alert.colour,
        display = alert.type,
    }
end

function Alerts.List()
    return RT.DB().alerts
end

function Alerts.Add(alert)
    local db = RT.DB()
    alert.id = db.nextID
    db.nextID = db.nextID + 1
    table.insert(db.alerts, alert)
    return alert
end

function Alerts.Duplicate(alert)
    local copy = Alerts.Parse(Alerts.Line(alert))
    copy.name = alert.name .. COPY_SUFFIX
    return Alerts.Add(copy)
end

function Alerts.Remove(alert)
    local list = Alerts.List()
    for i = 1, #list do
        if list[i] == alert then
            table.remove(list, i)
            return
        end
    end
end

function Alerts.For(encounterID, me)
    local reminders = {}
    local list = Alerts.List()
    for i = 1, #list do
        local alert = list[i]
        if alert.enabled and Alerts.Encounter(alert) == encounterID and Alerts.Loads(alert, me) then
            for t = 1, #alert.times do reminders[#reminders + 1] = Alerts.Reminder(alert, alert.times[t]) end
        end
    end
    return reminders
end

function Alerts.Export(list)
    local lines = {}
    for i = 1, #list do lines[i] = Alerts.Line(list[i]) end
    return table.concat(lines, "\n")
end

function Alerts.Import(text)
    local count, last = 0, nil
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        local alert = Alerts.Parse(line)
        if alert then
            last = Alerts.Add(alert)
            count = count + 1
        end
    end
    return count, last
end
