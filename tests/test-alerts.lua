-- test-alerts.lua: checks encounter alerts outside the game.
local db = { alerts = {}, nextID = 1 }
local RT = { DB = function() return db end }
assert(loadfile("ForeverRaidTools/Core/RaidData.lua"))("ForeverRaidTools", RT)
assert(loadfile("ForeverRaidTools/Core/Alerts.lua"))("ForeverRaidTools", RT)
local Alerts = RT.Alerts

local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local alert = Alerts.New()
alert.name, alert.encounterID, alert.type, alert.text = "Glacial; Slam", 9001, "Bar", "Tank hit"
alert.spellID, alert.lead, alert.phase = 871, 6, 2
alert.times = Alerts.Times("80, 24 ,x, -3, 136.5")
alert.say, alert.countdown = "Slam", 3
alert.roles, alert.classes, alert.names = { tank = true }, { WARRIOR = true, DRUID = true }, "Ironhide, Thornmane"
alert.colour = { r = 1, g = 0.5, b = 0 }

eq(Alerts.TimesText(alert.times), "24, 80, 136.5", "times are numbers, sorted, bad ones dropped")

local line = Alerts.Line(alert)
local back = Alerts.Parse(line)
eq(Alerts.Line(back), line, "an alert survives a round trip through text")
eq(back.name, "Glacial  Slam", "separators are stripped from names")
eq(back.encounterID, 9001, "boss")
eq(back.type, "Bar", "type")
eq(back.spellID, 871, "spell")
eq(back.phase, 2, "phase")
eq(#back.times, 3, "times")
eq(back.colour.g, 0.5, "colour")
eq(back.roles.tank, true, "roles")
eq(back.classes.DRUID, true, "classes")
eq(back.enabled, true, "enabled")
eq(Alerts.Parse("time:5;tag:everyone;text:x;"), nil, "a reminder line is not an alert")
eq(Alerts.Parse("alert:;").name, "New reminder", "an empty name gets a default")
eq(Alerts.Parse("alert:x;type:circle;").type, "Text", "an unknown type falls back to text")

local tank = { name = "ironhide", role = "tank", range = "melee", class = "WARRIOR" }
eq(Alerts.Loads(alert, tank), true, "role, class and name all match")
eq(Alerts.Loads(alert, { name = "ironhide", role = "healer", range = "ranged", class = "WARRIOR" }), false, "wrong role")
eq(Alerts.Loads(alert, { name = "ironhide", role = "tank", range = "melee", class = "PALADIN" }), false, "wrong class")
eq(Alerts.Loads(alert, { name = "calder", role = "tank", range = "melee", class = "WARRIOR" }), false, "wrong name")
local open = Alerts.New()
eq(Alerts.Loads(open, {}), true, "nothing ticked loads for everyone")
open.roles = { dps = true }
eq(Alerts.Loads(open, { role = "damager" }), true, "dps matches damage dealers")
open.roles = { ranged = true }
eq(Alerts.Loads(open, { role = "healer", range = "ranged" }), true, "ranged matches by range")

local reminder = Alerts.Reminder(alert, 24)
eq(reminder.time, 24, "reminder time")
eq(reminder.dur, 6, "lead becomes the reminder's lead")
eq(reminder.tts, "Slam", "custom words are spoken")
eq(reminder.display, "Bar", "display")
alert.say = ""
eq(Alerts.Reminder(alert, 24).tts, true, "no custom words speaks the text")
alert.tts = false
eq(Alerts.Reminder(alert, 24).tts, false, "speech off")
eq(Alerts.Reminder(Alerts.New(), 5).text, "New reminder", "an alert with no text or spell shows its name")

Alerts.Add(alert)
local copy = Alerts.Duplicate(alert)
eq(#Alerts.List(), 2, "duplicate adds")
eq(copy.id ~= alert.id, true, "with its own id")
eq(copy.name, "Glacial; Slam copy", "and a copy name")
eq(#Alerts.For(9001, tank), 6, "three times each for two alerts")
copy.enabled = false
eq(#Alerts.For(9001, tank), 3, "a disabled alert is skipped")
eq(#Alerts.For(9002, tank), 0, "another boss gets nothing")
eq(#Alerts.For(9001, { name = "sablewood", role = "healer", range = "ranged", class = "DRUID" }), 0, "nothing for a player it does not load for")
Alerts.Remove(copy)
eq(#Alerts.List(), 1, "remove")

local count = Alerts.Import(Alerts.Export(Alerts.List()) .. "\r\nnot an alert\nalert:Second;enc:9002;times:5;")
eq(count, 2, "import skips other lines")
eq(#Alerts.List(), 3, "imported alerts are added")

local onyxia = Alerts.New()
onyxia.boss, onyxia.times = "Onyxia", { 30 }
eq(Alerts.Encounter(onyxia), 1084, "a reminder saved by boss name fires on that boss's encounter")
local restored = Alerts.Parse(Alerts.Line(onyxia))
eq(restored.boss, "Onyxia", "the boss name survives export and import")
eq(Alerts.IsFor(restored, { name = "Onyxia", encounter = 1084 }), true, "a reminder belongs to its named boss")
eq(Alerts.IsFor(restored, { name = "Bandalar", encounter = 0 }), false, "and not to another")
local old = Alerts.New()
old.encounterID = 1084
eq(Alerts.IsFor(old, { name = "Onyxia", encounter = 1084 }), true, "an older reminder with only an encounter ID still finds its boss")
local early = Alerts.New()
early.boss = "Bandalar"
eq(Alerts.Encounter(early), 0, "a boss with no known encounter ID fires nothing yet")

print(("test-alerts: %d checks passed"):format(checks))
