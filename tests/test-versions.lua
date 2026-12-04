-- test-versions.lua: checks what a version check reports for this player and how answers from the raid are read.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local inRaid, canLead, shared = true, true, "time:5;tag:everyone;text:Hi;"
local listeners, asked, askedID, answered = {}, nil, nil, nil
local addons = { ForeverRaidTools = "0.1.0", Plain = false }
local env = setmetatable({
    C_AddOns = {
        IsAddOnLoaded = function(name) return addons[name] ~= nil and name ~= "Parked" end,
        GetAddOnMetadata = function(name) return addons[name] or nil end,
        DoesAddOnExist = function(name) return name == "Parked" end,
    },
    IsInRaid = function() return inRaid end,
    GetUnitName = function(unit) return unit == "player" and "Sablewood Skywolf" or ({ "Sablewood Skywolf", "Ironhide Stone", "Lumiel Dawn" })[tonumber(unit:match("%d+"))] end,
    GetRaidRosterInfo = function(i) return nil, nil, nil, nil, nil, "DRUID", nil, i ~= 3 end,
}, { __index = _G })
local roster = {
    { name = "sablewood skywolf", first = "sablewood", index = 1 },
    { name = "ironhide stone", first = "ironhide", index = 2 },
    { name = "lumiel dawn", first = "lumiel", index = 3 },
}
local RT = {
    Store = { SharedText = function() return shared end },
    Alerts = { List = function() return { { name = "Big Add" } } end, Line = function(alert) return "alert:" .. alert.name end },
    Comms = {
        SendVersionAsk = function(kind, id, name)
            if not canLead then return false end
            asked, askedID = kind .. ":" .. name, id
            return true
        end,
        SendVersion = function(id, value) answered = id .. ":" .. value end,
    },
    Roster = function() return roster end,
    BareName = function(name) return name:lower() end,
    Listen = function(name, fn) listeners[name] = fn end,
    Fire = function() end,
}
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk("ForeverRaidTools", RT)
end
Load("ForeverRaidTools/Core/Notes.lua")
Load("ForeverRaidTools/Core/Versions.lua")
local V = RT.Versions

eq(#V.Hash("abc"), 6, "hash is six characters")
eq(V.Hash("one\r\ntwo"), V.Hash("one\ntwo"), "carriage returns do not change the hash")
eq(V.Hash("one") ~= V.Hash("two"), true, "different text, different hash")

eq(V.Mine("A", "ForeverRaidTools"), "0.1.0", "addon version")
eq(V.Mine("A", "Plain"), "Loaded", "a loaded addon with no version")
eq(V.Mine("A", "Parked"), "Not loaded", "an addon that is switched off")
eq(V.Mine("A", "Nope"), "Not installed", "a missing addon")
eq(V.Mine("R", ""), V.Hash(shared), "raid reminders")
eq(V.Mine("E", "big add"), V.Hash("alert:Big Add"), "an alert is found whatever the case")
eq(V.Mine("E", "Other"), "Not found", "a missing alert")

eq(V.State(nil, "1"), "waiting", "no answer yet")
eq(V.State("1", "1"), "same", "same")
eq(V.State("2", "1"), "different", "different")

eq(V.Rows(), nil, "nothing before a check")
V.Check("A", "ForeverRaidTools")
eq(asked, "A:ForeverRaidTools", "the raid is asked")
local kind, name = V.Current()
eq(kind .. ":" .. name, "A:ForeverRaidTools", "the check remembers what it asked for")
local rows = V.Rows()
eq(#rows, 3, "one row per raider")
eq(rows[1].value, "0.1.0", "my own row is filled in")
eq(rows[2].value, "No reply", "waiting for an answer")
eq(rows[3].value, "Offline", "an offline raider")
listeners.VersionReceived("Ironhide Stone", askedID, "0.0.9|cff")
listeners.VersionReceived("Stranger", askedID, "0.1.0")
listeners.VersionReceived("Lumiel Dawn", "1", "0.1.0")
rows = V.Rows()
eq(rows[2].value, "0.0.9cff", "an answer, with escape characters removed")
eq(rows[2].state, "different", "an older version stands out")
eq(rows[3].state, "waiting", "an answer to somebody else's check is ignored")
local same, total = V.Summary()
eq(same .. "/" .. total, "1/3", "summary")

shared = nil
listeners.VersionAsked("R", "42", "")
eq(answered, "42:None loaded", "answering the leader")

canLead = false
V.Check("R", "")
eq(V.Rows(), nil, "a check that could not be sent shows nothing")
inRaid = false
V.Check("A", "ForeverRaidTools")
rows = V.Rows()
eq(#rows, 1, "alone: one row")
eq(rows[1].name, "Sablewood Skywolf", "alone: me")

print(("test-versions: %d checks passed"):format(checks))
