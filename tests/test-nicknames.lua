-- test-nicknames.lua: checks nickname storage, lookup, import and what is accepted from other players.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local settings = { enabled = true, share = "Both", accept = "Raid", raidFrames = false }
local db = { nicknames = { mine = "", known = {} } }
local listeners, sent = {}, {}
local env = setmetatable({
    CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end,
    GetUnitName = function() return "Sablewood Skywolf" end,
    IsInGuild = function() return true end,
}, { __index = _G })
local RT = {
    DB = function() return db end,
    Settings = function() return { nicknames = settings } end,
    BareName = function(name) return (name:gsub("%-.*$", "")):lower() end,
    Listen = function(name, fn) listeners[name] = fn end,
    Fire = function() end,
    OnReady = function() end,
    Comms = { SendNickname = function(nick, guild) sent[#sent + 1] = (guild and "guild:" or "raid:") .. nick end },
}
local chunk = assert(loadfile("ForeverRaidTools/Core/Nicknames.lua"))
setfenv(chunk, env)
chunk("ForeverRaidTools", RT)
local N = RT.Nicknames

eq(N.Clean("  Sa ble "), "Sable", "spaces are removed")
eq(N.Clean("a|cffff0000b;c:d,e=f~g^h"), "acffff0000bcdefgh", "separators and colour escapes are removed")
eq(N.Clean(("x"):rep(76)), "", "too long is dropped")
eq(N.Clean(nil), "", "nil")

eq(N.Set(" Ironhide Stone-Realm ", "Iron"), true, "set")
eq(db.nicknames.known["ironhide stone"].name, "Ironhide Stone", "the realm is dropped and the name keeps its case")
eq(N.Of("ironhide stone"), "Iron", "found by full name")
eq(N.Of("ironhide other"), nil, "another surname does not match")
eq(N.Set("Lumiel", "Lumi"), true, "set by first name")
eq(N.Of("lumiel dawn"), "Lumi", "a first-name entry matches any surname")
eq(N.Set("", "x"), false, "no player")
eq(N.Set("Someone", " "), false, "no nickname")

eq(N.Tag(), nil, "no tag without a nickname")
N.SetMine("Sa ble")
eq(N.Mine(), "Sable", "my nickname is cleaned")
eq(N.Tag(), "sable", "the tag is lower case")
eq(N.Of("sablewood skywolf"), "Sable", "my own character resolves to my nickname")
eq(table.concat(sent, " "), "raid:Sable guild:Sable", "a new nickname goes to the raid and the guild")
sent = {}
N.SetMine("Sable")
eq(#sent, 0, "an unchanged nickname is not sent again")
settings.share = "Raid"
N.SetMine("")
eq(table.concat(sent, " "), "raid:", "clearing it tells the raid")
N.SetMine("Sable")

settings.enabled = false
eq(N.Tag(), nil, "off: no tag")
eq(N.Of("ironhide stone"), nil, "off: no lookups")
settings.enabled = true

local Receive = listeners.NicknameReceived
Receive("Rainmoot Vale", "Rain", "RAID")
eq(N.Of("rainmoot vale"), "Rain", "accepted from the raid")
Receive("Quillon Ash", "Quill", "GUILD")
eq(N.Of("quillon ash"), nil, "the guild is ignored when only the raid is accepted")
Receive("Quillon Ash", "Quill", "WHISPER")
eq(N.Of("quillon ash"), nil, "other channels are ignored")
Receive("Rainmoot Vale", "", "INSTANCE_CHAT")
eq(N.Of("rainmoot vale"), nil, "an empty nickname removes the entry")
settings.accept = "Nobody"
Receive("Rainmoot Vale", "Rain", "RAID")
eq(N.Of("rainmoot vale"), nil, "nobody accepted")

eq(N.Import("Brisa Kestrel = Bri\r\nnot a line\nSorrel=So\n = x\n"), 2, "import counts the good lines")
eq(N.Of("brisa kestrel"), "Bri", "imported")
local list = N.List()
eq(#list, 4, "list length")
eq(list[1].key, "brisa kestrel", "the list is sorted")
N.Remove("brisa kestrel")
eq(#N.List(), 3, "remove")
N.Wipe()
eq(#N.List(), 0, "wipe")

print(("test-nicknames: %d checks passed"):format(checks))
