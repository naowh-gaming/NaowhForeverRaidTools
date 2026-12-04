-- Versions.lua: asks the raid which version of an addon, the raid reminders or one boss reminder each player has.
local _, RT = ...

local Versions = {}
RT.Versions = Versions

local MAX_NAME, MAX_VALUE = 60, 40
local HASH_SPAN = 16777216

local TEXT_NOT_INSTALLED = "Not installed"
local TEXT_NOT_LOADED = "Not loaded"
local TEXT_NO_VERSION = "Loaded"
local TEXT_NO_REMINDERS = "None loaded"
local TEXT_NO_ALERT = "Not found"
local TEXT_WAITING = "No reply"
local TEXT_OFFLINE = "Offline"

local check

function Versions.Hash(text)
    local hash = 5381
    text = text:gsub("\r", "")
    for i = 1, #text do hash = (hash * 33 + text:byte(i)) % HASH_SPAN end
    return ("%06x"):format(hash)
end

function Versions.State(value, mine)
    if not value then return "waiting" end
    return value == mine and "same" or "different"
end

function Versions.Mine(kind, name)
    if kind == "A" then
        if name == RT.NAME then return RT.VERSION end
        if C_AddOns.IsAddOnLoaded(name) then return C_AddOns.GetAddOnMetadata(name, "Version") or TEXT_NO_VERSION end
        return C_AddOns.DoesAddOnExist(name) and TEXT_NOT_LOADED or TEXT_NOT_INSTALLED
    elseif kind == "R" then
        local text = RT.Store.SharedText()
        return text and Versions.Hash(text) or TEXT_NO_REMINDERS
    end
    local alerts = RT.Alerts.List()
    for i = 1, #alerts do
        if alerts[i].name:sub(1, MAX_NAME):lower() == name:lower() then return Versions.Hash(RT.Alerts.Line(alerts[i])) end
    end
    return TEXT_NO_ALERT
end

function Versions.Check(kind, name)
    name = name:sub(1, MAX_NAME)
    check = { id = tostring(math.random(100000, 999999)), kind = kind, name = name, mine = Versions.Mine(kind, name),
        values = {} }
    if IsInRaid() and not RT.Comms.SendVersionAsk(kind, check.id, name) then check = nil end
    RT.Fire("VersionsChanged")
end

function Versions.Current()
    if check then return check.kind, check.name, check.id end
end

function Versions.Rows()
    if not check then return nil end
    local rows = {}
    if not IsInRaid() then
        rows[1] = { name = GetUnitName("player", true), value = check.mine, state = "same" }
        return rows
    end
    local mine = RT.BareName(GetUnitName("player", true))
    for _, member in ipairs(RT.Roster()) do
        local _, _, _, _, _, classFile, _, online = GetRaidRosterInfo(member.index)
        local value = member.name == mine and check.mine or check.values[member.name]
        local row = { name = GetUnitName("raid" .. member.index, true), class = classFile, value = value, state = Versions.State(value, check.mine) }
        if not value then row.value = online and TEXT_WAITING or TEXT_OFFLINE end
        rows[#rows + 1] = row
    end
    return rows
end

function Versions.Summary()
    local rows = Versions.Rows()
    if not rows then return nil end
    local same = 0
    for i = 1, #rows do
        if rows[i].state == "same" then same = same + 1 end
    end
    return same, #rows
end

RT.Listen("VersionAsked", function(kind, id, name)
    RT.Comms.SendVersion(id, Versions.Mine(kind, name:sub(1, MAX_NAME)))
end)
RT.Listen("VersionReceived", function(sender, id, value)
    if not check or id ~= check.id then return end
    local member = RT.Notes.FindMember(RT.Roster(), RT.BareName(sender))
    if not member then return end
    check.values[member.name] = value:gsub("|", ""):sub(1, MAX_VALUE)
    RT.Fire("VersionsChanged")
end)
