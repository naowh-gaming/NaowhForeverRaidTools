-- test-notes.lua: checks the note parser and tag matching outside the game.
local RT = {}
assert(loadfile("ForeverRaidTools/Core/Notes.lua"))("ForeverRaidTools", RT)
local Notes = RT.Notes

local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local note = Notes.Parse(table.concat({
    "EncounterID:9001;Name:Heroic prog;Difficulty:Heroic",
    "invitelist:Ironhide,,Lumiel",
    "time:-5;tag:everyone;text:Pre-pot;",
    "time:22;tag:Ironhide;spellid:871;",
    "time:50;tag:everyone;text:Spread {circle};countdown:3;",
    "time:12;ph:2;tag:healer;text:Big heals;TTS:true;",
    "time:34;ph:2.5;tag:group1 group2;text:Soak: left;colors:1 0.8 0.2;DisplayType:bar;dur:60;",
    "time:40;tag:Calder;",
    "time:abc;tag:Calder;text:x;",
    "time:5;text:nobody;",
    "assign:Soak the left pool;tag:group1 group2",
    "assign:ignored without a tag",
    "intstart",
    "Grimtusk Quillon",
    "",
    "Brisa Kestrel Fenna",
    "intend",
    "Lust on pull.",
}, "\r\n"))

eq(#note.encounters, 1, "encounters")
eq(note.encounters[1].id, 9001, "encounter id")
eq(note.encounters[1].name, "Heroic prog", "encounter name")
eq(#note.reminders, 5, "reminders")
eq(#note.problems, 3, "problems")
eq(note.problems[1].line, 8, "first problem line")

local pre, wall, spread, heals, soak = unpack(note.reminders)
eq(pre.time, -5, "pre-pull time")
eq(pre.phase, 1, "pre-pull phase")
eq(wall.spellID, 871, "spell id")
eq(wall.text, nil, "spell reminder has no text")
eq(spread.countdown, 3, "countdown")
eq(heals.phase, 2, "phase")
eq(heals.tts, true, "tts true")
eq(soak.phase, 2.5, "decimal phase")
eq(soak.text, "Soak: left", "text keeps its colon")
eq(soak.display, "Bar", "display type is case-insensitive")
eq(soak.dur, 34, "duration is capped at the time")
eq(soak.colour.g, 0.8, "colour")
eq(soak.colour.a, 1, "alpha defaults to 1")

eq(#note.assigns, 1, "assigns need a tag")
eq(#note.interrupts, 2, "interrupt groups")
eq(note.interrupts[2][3], "Fenna", "interrupt names")
eq(note.invite.positional, true, "comma list keeps slots")
eq(#note.invite, 3, "invite slots")
eq(note.invite[2], "", "empty slot kept")
eq(#note.lines, 1, "free text lines")
eq(note.lines[1], "Lust on pull.", "free text")

local noBoss = Notes.Parse("time:5;tag:everyone;text:x;")
eq(#noBoss.reminders, 0, "reminder without a boss is rejected")
eq(#noBoss.problems, 1, "reminder without a boss is a problem")
eq(#Notes.Parse("EncounterID:0;Name:x\ntime:5;tag:everyone;text:x;").reminders, 0, "encounter 0 is rejected")
eq(#Notes.Parse(nil).reminders, 0, "nil text")

local two = Notes.Parse("EncounterID:1;Name:a\ntime:1;tag:everyone;text:a;\nEncounterID:2;Name:b\ntime:1;tag:everyone;text:b;")
eq(two.reminders[1].encounterID, 1, "first boss")
eq(two.reminders[2].encounterID, 2, "second boss")

local me = { name = "sablewood", role = "healer", range = "ranged", group = "group1", specID = "105", classID = "11" }
eq(Notes.Matches("Sablewood", me), true, "name, any case")
eq(Notes.Matches("Ironhide Sablewood", me), true, "one of several")
eq(Notes.Matches("Ironhide", me), false, "someone else")
eq(Notes.Matches("healer", me), true, "role")
eq(Notes.Matches("tank", me), false, "other role")
eq(Notes.Matches("dps", me), false, "dps alias, healer")
eq(Notes.Matches("dps", { role = "damager" }), true, "dps alias")
eq(Notes.Matches("group1 group2", me), true, "group")
eq(Notes.Matches("group3", me), false, "other group")
eq(Notes.Matches("ranged", me), true, "range")
eq(Notes.Matches("105", me), true, "spec id")
eq(Notes.Matches("11", me), true, "class id")
eq(Notes.Matches("everyone", me), true, "everyone")
eq(Notes.Matches(" Everyone ", me, true), false, "everyone ignored")
eq(Notes.Matches("everyone Ironhide", me), false, "everyone only counts alone")
eq(Notes.Matches("x", {}), false, "empty player")

local named = { name = "glyadin", fullName = "glyadin skywolf" }
eq(Notes.Matches("Glyadin", named), true, "first name alone")
eq(Notes.Matches("Glyadin Skywolf", named), true, "full name")
eq(Notes.Matches("Ironhide  glyadin   SKYWOLF Lumiel", named), true, "full name among others, any spacing")
named.sharedFirst = true
eq(Notes.Matches("Glyadin", named), false, "a shared first name alone is not enough")
eq(Notes.Matches("Glyadin Otherson", named), false, "the other player's full name")
eq(Notes.Matches("Glyadin Skywolf", named), true, "my full name still matches")

local roster = {
    { name = "glyadin skywolf", first = "glyadin", rank = 2 },
    { name = "glyadin otherson", first = "glyadin", rank = 0 },
    { name = "lumiel dawn", first = "lumiel", rank = 1 },
}
eq(Notes.FindMember(roster, "glyadin otherson").rank, 0, "exact full name")
eq(Notes.FindMember(roster, "lumiel").rank, 1, "a unique first name finds the member")
eq(Notes.FindMember(roster, "glyadin"), nil, "an ambiguous first name finds nobody")
eq(Notes.FindMember(roster, "lumiel dusk"), nil, "a different surname is a different player")
eq(Notes.FindMember(roster, "nobody"), nil, "not in the raid")

eq(Notes.Key(two.reminders[1]) ~= Notes.Key(two.reminders[2]), true, "keys differ per boss")
eq(Notes.Header(9001, "Heroic prog"), "EncounterID:9001;Name:Heroic prog", "header")

eq(#note.rows, 8, "every time line is a row, valid or not")
eq(note.rows[1].line, 3, "rows remember their line")
eq(note.rows[6].problem ~= nil, true, "a bad row carries its problem")
eq(note.header.Name, "Heroic prog", "header fields")

local text = "EncounterID:5;Name:a;Difficulty:Heroic\ntime:10;tag:everyone;text:Spread;custom:1;\nfree line"
local edited = Notes.SetField(text, 2, "tag", "healer; tank")
eq(edited, "EncounterID:5;Name:a;Difficulty:Heroic\ntime:10;tag:healer  tank;text:Spread;custom:1;\nfree line", "set a field, keep unknown keys, strip separators")
eq(Notes.SetField(text, 2, "text", ""):match("\n(.-)\n"), "time:10;tag:everyone;custom:1;", "an empty value removes the key")
eq(Notes.SetField(text, 2, "time", ""):match("\n(.-)\n"), "time:0;tag:everyone;text:Spread;custom:1;", "time never disappears")
eq(Notes.SetField(text, 9, "tag", "x"), text, "a missing line changes nothing")
eq(Notes.RemoveLine(text, 2), "EncounterID:5;Name:a;Difficulty:Heroic\nfree line", "remove a line")
local added, line = Notes.AddReminder(text)
eq(line, 4, "a new reminder goes last")
eq(#Notes.Parse(added).reminders, 2, "and parses")
eq(Notes.SetHeader(text, "7", "b"):match("^(.-)\n"), "EncounterID:7;Name:b", "replace the header, dropping a difficulty")
eq(Notes.SetHeader("time:1;tag:everyone;text:x;", "", "b"), "EncounterID:0;Name:b\ntime:1;tag:everyone;text:x;", "add a missing header")

local sections = Notes.Sections("EncounterID:1;Name:a;Difficulty:Heroic\ntime:1;tag:everyone;text:a;\nEncounterID:2;Name:b\ntime:1;tag:everyone;text:b;")
eq(#sections, 2, "one section per boss")
eq(sections[2].fields.Name, "b", "section header")
eq(sections[1].text, "EncounterID:1;Name:a;Difficulty:Heroic\ntime:1;tag:everyone;text:a;", "section text")
eq(#Notes.Sections("time:1;tag:everyone;text:a;"), 1, "text without a header is one section")

local timed = Notes.Parse(table.concat({
    "phase:2;at:72;",
    "EncounterID:1084;Name:Onyxia",
    "phase:2;at:72;",
    "phase:1;at:5;",
    Notes.RowLine("c1", "Adds; whelps"),
    Notes.CastLine(18435, 1, 14, 2),
    "cast:c1;time:x;",
    "time:10;ph:2;tag:everyone;text:Hide;",
}, "\n"))
local timings = timed.timings[1084]
eq(timed.timings[0], nil, "timings before a boss header are ignored")
eq(timings.phases[2].at, 72, "phase start")
eq(timings.phases[1], nil, "phase 1 always starts at the pull")
eq(timings.rows[1].name, "Adds  whelps", "row names lose semicolons")
eq(timings.casts[1].row .. "/" .. timings.casts[1].time .. "/" .. timings.casts[1].dur, "18435/14/2", "cast")
eq(#timings.casts, 1, "a cast without a time is skipped")
eq(#timed.reminders, 1, "timing lines are not reminders")
eq(#timed.lines, 0, "or free text")
local starts = Notes.PhaseStarts(timings)
eq(starts[1] .. "/" .. starts[2], "0/72", "phase starts")
eq(Notes.PhaseStarts()[1], 0, "no timings: only the pull")
eq(Notes.SetLine("a\nb", 2, "c"), "a\nc", "set a line")
local appended, at = Notes.InsertLine("a", "b")
eq(appended .. at, "a\nb2", "with no boss a line goes at the end")
local twoBosses = "EncounterID:1;Name:a\ntime:1;tag:everyone;text:a;\nEncounterID:2;Name:b\ntime:1;tag:everyone;text:b;"
local inserted, where = Notes.InsertLine(twoBosses, "cast:x;ph:1;time:5;dur:2;", 1)
eq(where, 3, "a line for the first boss goes at the end of its own section")
eq(#Notes.Parse(inserted).timings[1].casts, 1, "so it belongs to that boss")
eq(select(2, Notes.InsertLine(twoBosses, "x", 2)), 5, "the last boss's section ends with the note")
eq(select(2, Notes.AddReminder(twoBosses, 1)), 3, "a new reminder joins its boss's section")

RT.BossTimes = { [7] = { { 18435, 2, 13 } } }
local builtIn = Notes.BuiltIn(7)
eq(builtIn[1].row .. "/" .. builtIn[1].phase .. "/" .. builtIn[1].time, "18435/2/13", "built-in times read as note casts")
eq(Notes.BuiltIn(8), nil, "a boss with no built-in times has none")

print(("test-notes: %d checks passed"):format(checks))
