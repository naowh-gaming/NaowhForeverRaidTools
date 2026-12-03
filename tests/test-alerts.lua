-- test-alerts.lua: checks encounter alerts outside the game.
local db = { alerts = {}, nextID = 1 }
_G.IsPlayerSpell = function(id) return id == 6795 end
local RT = { DB = function() return db end, OnReady = function(fn) fn() end }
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
alert.spellID, alert.lead, alert.phases = 871, 6, { 2 }
alert.times = Alerts.Times("80, 24 ,x, -3, 136.5")
alert.say, alert.countdown = "Slam", 3
alert.roles, alert.classes, alert.names = { tank = true }, { WARRIOR = true, DRUID = true }, "Ironhide, Thornmane"
alert.colour = { r = 1, g = 0.5, b = 0 }

eq(Alerts.TimesText(alert.times), "24, 80, 136.5", "times are numbers, sorted, bad ones dropped")
eq(Alerts.TimesText(Alerts.Times("1:08, 45, 0:05.5")), "5.5, 45, 68", "minutes and seconds")

local line = Alerts.Line(alert)
local back = Alerts.Parse(line)
eq(Alerts.Line(back), line, "an alert survives a round trip through text")
eq(back.name, "Glacial  Slam", "separators are stripped from names")
eq(back.encounterID, 9001, "boss")
eq(back.type, "Bar", "type")
eq(back.spellID, 871, "spell")
eq(back.phases[1], 2, "phase")
eq(#back.times, 3, "times")
eq(back.colour.g, 0.5, "colour")
eq(back.roles.tank, true, "roles")
eq(back.classes.DRUID, true, "classes")
eq(back.enabled, true, "enabled")
eq(Alerts.Parse("time:5;tag:everyone;text:x;"), nil, "a reminder line is not an alert")
eq(Alerts.Parse("alert:;").name, "New reminder", "an empty name gets a default")
eq(Alerts.Parse("alert:x;type:circle;").type, "Circle", "circle survives import")
eq(Alerts.Parse("alert:x;type:blob;").type, "Text", "an unknown type falls back to text")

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

local full = Alerts.New()
full.type, full.sticky, full.hideTimer, full.hideSwipe, full.ticks = "Bar", 2, true, true, { 2, 5 }
full.listIcon, full.taunt, full.glow, full.glowColour = 871, true, "Ironhide Lumiel", { r = 0, g = 1, b = 0 }
full.ink, full.sound, full.specs = { r = 1, g = 1, b = 1 }, "Bell", { ["105"] = true }
full.phases, full.ownTimes, full.phaseTimes = { 1, 3 }, true, { [1] = { 18, 68 }, [3] = { 5 } }
local fullLine = Alerts.Line(full)
eq(Alerts.Line(Alerts.Parse(fullLine)), fullLine, "every new option survives a round trip")
local parsed = Alerts.Parse(fullLine)
eq(Alerts.TimesText(parsed.phaseTimes[3]), "5", "times per phase")
eq(parsed.specs["105"], true, "specs")
eq(#Alerts.Parse("alert:x;ph:2,1;").phases, 2, "several phases")
eq(Alerts.Parse("alert:x;ph:;").phases[1], 1, "no phase means phase 1")
eq(Alerts.Loads(full, { specID = "105" }), true, "a ticked spec loads")
eq(Alerts.Loads(full, { specID = "104" }), false, "another spec does not")
local fullReminder = Alerts.Reminder(full, 5, 3)
eq(fullReminder.phase .. "/" .. fullReminder.sticky .. "/" .. fullReminder.sound, "3/2/Bell", "a reminder carries its phase, stay-up time and sound")
eq(#fullReminder.glowUnits .. "/" .. #fullReminder.ticks, "2/2", "and its glow names and bar ticks")
eq(fullReminder.spellID, 6795, "the taunt option swaps in the taunt the player knows")

local saved = { name = "Old", group = "", enabled = true, encounterID = 1084, boss = "", type = "Text", text = "", lead = 8,
    phase = 2, times = { 30 }, tts = true, say = "", ttsTimer = 5, countdown = 0, roles = {}, classes = {}, names = "" }
Alerts.Upgrade(saved)
eq(saved.phases[1] .. "/" .. tostring(saved.phase) .. "/" .. saved.sticky, "2/nil/0", "a saved reminder from before gets its phase list and new defaults")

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
copy.phases = { 2, 3 }
eq(#Alerts.For(9001, tank), 9, "the same times again in a second phase")
copy.ownTimes, copy.phaseTimes = true, { [3] = { 5 } }
eq(#Alerts.For(9001, tank), 4, "own times per phase; a phase with none fires nothing")
copy.phases, copy.ownTimes = { 2 }, false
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

local casts = {
    { row = "100", phase = 1, time = 68 }, { row = "100", phase = 1, time = 18 }, { row = "200", phase = 1, time = 5 },
}
local made = Alerts.New()
Alerts.SetCastTimes(made, casts, 100)
eq(Alerts.TimesText(made.times), "18, 68", "an ability's placed casts become its trigger times")
eq(made.ownTimes, false, "casts in phase 1 only share one list")
casts[#casts + 1] = { row = "100", phase = 2, time = 30 }
made = Alerts.New()
Alerts.SetCastTimes(made, casts, 100)
eq(table.concat(made.phases, ","), "1,2", "casts in two phases fire in both")
eq(made.ownTimes and Alerts.TimesText(made.phaseTimes[2]), "30", "each phase keeps its own casts")
made = Alerts.New()
Alerts.SetCastTimes(made, casts, 300)
eq(#made.times, 0, "an ability with no placed casts starts with no times")

print(("test-alerts: %d checks passed"):format(checks))
