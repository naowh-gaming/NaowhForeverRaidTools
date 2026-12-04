-- Profiles.lua: profile storage (create, load, copy, reset, delete, main) and the text form a profile is shared in.
local _, RT = ...

local Profiles = {}
RT.Profiles = Profiles

local HEADER = "FRT profile 1"
local ALERTS_MARK, SOUNDS_MARK = "[alerts]", "[aurasounds]"
-- Profile strings made before Pace was removed can carry a [pace] section: it is read and dropped.
local SECTIONS = { [ALERTS_MARK] = "alerts", [SOUNDS_MARK] = "sounds", ["[pace]"] = "dropped" }
local MAX_NAME = 40
local SHARE = { Raid = true, Guild = true, Both = true, Nobody = true }
local CHOICES = {
    spellDisplay = { Icon = true, Bar = true, Text = true, Circle = true },
    countVoice = { Naowh = true, ["Text-to-speech"] = true },
    ["text.grow"] = { Down = true, Up = true },
    ["bar.grow"] = { Down = true, Up = true },
    ["icon.grow"] = { Right = true, Left = true, Down = true, Up = true },
    ["circle.shape"] = { Ring = true, Disc = true },
    ["interrupt.unit"] = { Target = true, Focus = true, ["Boss 1"] = true },
    ["nicknames.share"] = SHARE,
    ["auraSounds.channel"] = { Master = true, SFX = true, Music = true, Ambience = true, Dialog = true },
    ["nicknames.accept"] = SHARE,
    ["raidList.open"] = { ["When I join a raid group"] = true, ["At a day and time"] = true, ["Only with /raidlist"] = true },
    ["raidList.day"] = { ["Every day"] = true, Monday = true, Tuesday = true, Wednesday = true, Thursday = true,
        Friday = true, Saturday = true, Sunday = true },
}

local BORDER_STYLES = {}
for _, name in ipairs(RT.Media.BORDERS) do BORDER_STYLES[name] = true end
for _, store in ipairs({ "text", "bar", "icon", "notice", "interrupt", "bossBar", "bossEmph", "noteView", "markers" }) do
    CHOICES[store .. ".borderStyle"] = BORDER_STYLES
end
CHOICES["tools.breakBorderStyle"] = BORDER_STYLES
CHOICES["icon.timerAt"] = {}
for _, name in ipairs(RT.Media.POSITIONS) do CHOICES["icon.timerAt"][name] = true end
local ALIGN = { Left = true, Center = true, Right = true }
CHOICES["bossBar.outline"] = { None = true, Thin = true, Thick = true }
CHOICES["bossBar.nameAlign"], CHOICES["bossBar.timeAlign"] = ALIGN, ALIGN
CHOICES["bossBar.iconSide"] = { Left = true, Right = true }
CHOICES["markers.visibility"] = { ["In a raid"] = true, ["In a group"] = true, Always = true }
CHOICES["bossBar.grow"], CHOICES["bossEmph.grow"] = { Up = true, Down = true }, { Up = true, Down = true }

CHOICES["general.scale"] = {}
for _, scale in ipairs(RT.WINDOW_SCALES) do CHOICES["general.scale"][scale] = true end

local PROBLEM_NOT_PROFILE = "That is not a Raid Tools profile string."
local IMPORTED_NAME = "Imported"

local function Trim(s)
    return (s:match("^%s*(.-)%s*$"))
end

local function SortedKeys(t)
    local keys = {}
    for key in pairs(t) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

local function Flatten(schema, source, prefix, lines)
    for _, key in ipairs(SortedKeys(schema)) do
        local default, value = schema[key], source and source[key]
        if type(default) == "table" then
            Flatten(default, type(value) == "table" and value or nil, prefix .. key .. ".", lines)
        else
            if value == nil then value = default end
            lines[#lines + 1] = prefix .. key .. "=" .. tostring(value)
        end
    end
end

local function Decode(path, text, default)
    local kind = type(default)
    if kind == "boolean" then
        if text == "true" then return true end
        if text == "false" then return false end
    elseif kind == "number" then
        return tonumber(text)
    elseif kind == "string" then
        if not CHOICES[path] or CHOICES[path][text] then return text end
    end
end

local function Place(values, schema, path, text)
    local node, target, walked = schema, values, ""
    local parts = {}
    for part in path:gmatch("[^.]+") do parts[#parts + 1] = part end
    for i = 1, #parts - 1 do
        node = type(node) == "table" and node[parts[i]] or nil
        if type(node) ~= "table" then return end
        target[parts[i]] = target[parts[i]] or {}
        target = target[parts[i]]
        walked = walked .. parts[i] .. "."
    end
    local key = parts[#parts]
    local default = key and node[key]
    if default == nil or type(default) == "table" then return end
    local value = Decode(walked .. key, text, default)
    if value ~= nil then target[key] = value end
end

function Profiles.Export(name, schema, source, alertsText, soundsText)
    local lines = { HEADER, "name=" .. name }
    Flatten(schema, source, "", lines)
    if alertsText and alertsText ~= "" then
        lines[#lines + 1] = ALERTS_MARK
        lines[#lines + 1] = alertsText
    end
    if soundsText and soundsText ~= "" then
        lines[#lines + 1] = SOUNDS_MARK
        lines[#lines + 1] = soundsText
    end
    return table.concat(lines, "\n")
end

function Profiles.Parse(text, schema)
    local lines = {}
    for line in ((text or "") .. "\n"):gmatch("(.-)\r?\n") do
        line = Trim(line)
        if line ~= "" then lines[#lines + 1] = line end
    end
    if lines[1] ~= HEADER then return nil, PROBLEM_NOT_PROFILE end
    local parsed = { name = IMPORTED_NAME, values = {}, alerts = {}, sounds = {}, dropped = {} }
    local section
    for i = 2, #lines do
        local line = lines[i]
        if SECTIONS[line] then
            section = parsed[SECTIONS[line]]
        elseif section then
            section[#section + 1] = line
        else
            local path, value = line:match("^([%w_.]+)=(.*)$")
            if path == "name" then
                value = Trim(value):sub(1, MAX_NAME)
                if value ~= "" then parsed.name = value end
            elseif path then
                Place(parsed.values, schema, path, Trim(value))
            end
        end
    end
    return parsed
end

function Profiles.FreeName(taken, name)
    if not taken[name] then return name end
    local n = 2
    while taken[name .. " " .. n] do n = n + 1 end
    return name .. " " .. n
end

function Profiles.List()
    return SortedKeys(RT.DB().profiles)
end

function Profiles.Active()
    return RT.Char().profile
end

function Profiles.Main()
    return RT.DB().main
end

function Profiles.Create(name, values)
    local db = RT.DB()
    name = Profiles.FreeName(db.profiles, Trim(name):sub(1, MAX_NAME))
    db.profiles[name] = values or {}
    return name
end

function Profiles.Load(name)
    if RT.DB().profiles[name] then RT.SetProfile(name) end
end

local function Copy(source)
    local copy = {}
    for key, value in pairs(source) do copy[key] = type(value) == "table" and Copy(value) or value end
    return copy
end

function Profiles.CopyIntoActive(name)
    local db = RT.DB()
    if not db.profiles[name] or name == Profiles.Active() then return end
    db.profiles[Profiles.Active()] = Copy(db.profiles[name])
    RT.SetProfile(Profiles.Active())
end

function Profiles.Reset(name)
    local db = RT.DB()
    if not db.profiles[name] then return end
    db.profiles[name] = {}
    if name == Profiles.Active() then RT.SetProfile(name) end
end

function Profiles.CanDelete(name)
    return name ~= Profiles.Active() and name ~= Profiles.Main()
end

function Profiles.Delete(name)
    if Profiles.CanDelete(name) then RT.DB().profiles[name] = nil end
end

function Profiles.SetMain(name)
    if RT.DB().profiles[name] then RT.DB().main = name end
end

function Profiles.UseEverywhere(name)
    local db = RT.DB()
    if not db.profiles[name] then return end
    for _, char in pairs(db.chars) do char.profile = name end
    db.main = name
    RT.SetProfile(name)
end

function Profiles.ExportActive(withData)
    local alerts = withData and RT.Alerts.Export(RT.Alerts.List()) or nil
    local sounds = withData and RT.AuraSounds.Export() or nil
    return Profiles.Export(Profiles.Active(), RT.Schema(), RT.Settings(), alerts, sounds)
end

function Profiles.Import(text, withAlerts)
    local parsed, problem = Profiles.Parse(text, RT.Schema())
    if not parsed then return nil, problem end
    local name = Profiles.Create(parsed.name, parsed.values)
    local alerts = 0
    if withAlerts and #parsed.alerts > 0 then alerts = RT.Alerts.Import(table.concat(parsed.alerts, "\n")) end
    if withAlerts and #parsed.sounds > 0 then RT.AuraSounds.Import(table.concat(parsed.sounds, "\n")) end
    return name, alerts
end
