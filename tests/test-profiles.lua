-- test-profiles.lua: checks profile storage and the share string outside the game.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local schema = {
    ttsEnabled = true, ttsVolume = 100, spellDisplay = "Icon",
    text = { grow = "Down", size = 34, colour = { r = 1, g = 0.5, b = 0 } },
    icon = { grow = "Right", showTimer = true },
}
local db = { profiles = { Default = {}, Raid = { ttsVolume = 40, text = { size = 50 } } }, chars = { a = { profile = "Default" }, b = { profile = "Raid" } }, main = "Default" }
local char = db.chars.a
local imported, importedSounds
local RT = {
    DB = function() return db end,
    AuraSounds = { Export = function() return "aurasound:1;" end, Import = function(text) importedSounds = text return 1 end },
    WINDOW_SCALES = { "100%" },
    Media = { BORDERS = { "Solid", "Pixels" }, POSITIONS = { "Center", "Top" } },
    Char = function() return char end,
    Schema = function() return schema end,
    Settings = function() return db.profiles[char.profile] end,
    SetProfile = function(name) char.profile = name end,
    Alerts = { Export = function() return "alert:One;" end, List = function() return {} end, Import = function(text) imported = text return 2 end },
}
assert(loadfile("ForeverRaidTools/Core/Profiles.lua"))("ForeverRaidTools", RT)
local P = RT.Profiles

local exported = P.Export("Raid", schema, db.profiles.Raid)
local text = exported .. "\n"
eq(text:match("^(.-)\n"), "FRT profile 1", "header")
eq(text:find("\nttsVolume=40\n", 1, true) ~= nil, true, "a changed value")
eq(text:find("\nttsEnabled=true\n", 1, true) ~= nil, true, "a default value is written too")
eq(text:find("\ntext.size=50\n", 1, true) ~= nil, true, "a nested value")
eq(text:find("\ntext.colour.g=0.5", 1, true) ~= nil, true, "a doubly nested default")
eq(text:find("[alerts]", 1, true), nil, "no alerts unless asked")

local parsed = P.Parse(exported, schema)
eq(parsed.name, "Raid", "name")
eq(parsed.values.ttsVolume, 40, "number")
eq(parsed.values.ttsEnabled, true, "boolean")
eq(parsed.values.text.size, 50, "nested number")
eq(parsed.values.text.colour.b, 0, "doubly nested")
eq(parsed.values.icon.showTimer, true, "nested boolean")

local hostile = table.concat({
    "FRT profile 1", "name=  ", "ttsVolume=loud", "ttsEnabled=maybe", "spellDisplay=Sphere", "text.grow=Sideways",
    "icon.grow=Left", "text=5", "text.colour=red", "unknown=1", "text.unknown.deep=1", "anchors.Text.x=5", "=1", "junk",
    "[alerts]", "alert:Two;", "alert:Three;",
}, "\r\n")
parsed = P.Parse(hostile, schema)
eq(parsed.name, "Imported", "an empty name gets a default")
eq(parsed.values.ttsVolume, nil, "a non-number is dropped")
eq(parsed.values.ttsEnabled, nil, "a non-boolean is dropped")
eq(parsed.values.spellDisplay, nil, "a value outside the choices is dropped")
eq(parsed.values.text.grow, nil, "a nested value outside the choices is dropped")
eq(parsed.values.icon.grow, "Left", "a valid choice is kept")
eq(parsed.values.text.colour, nil, "a table cannot be replaced by a value")
eq(parsed.values.unknown, nil, "unknown keys are dropped")
eq(parsed.values.anchors, nil, "paths outside the schema are dropped")
eq(#parsed.alerts, 2, "alert lines are kept apart")
eq(select(2, P.Parse("time:5;tag:everyone;text:x;", schema)), "That is not a Raid Tools profile string.", "other text is refused")
eq(P.Parse(nil, schema), nil, "nil text is refused")

eq(P.FreeName({ Raid = true, ["Raid 2"] = true }, "Raid"), "Raid 3", "a taken name gets a number")
eq(table.concat(P.List(), ","), "Default,Raid", "list is sorted")
eq(P.Create("Raid"), "Raid 2", "create avoids a taken name")
eq(P.CanDelete("Default"), false, "the active and main profile stays")
eq(P.CanDelete("Raid"), true, "another profile can go")
P.Load("Raid")
eq(P.Active(), "Raid", "load")
P.Load("Missing")
eq(P.Active(), "Raid", "loading a missing profile does nothing")
P.CopyIntoActive("Default")
eq(db.profiles.Raid.ttsVolume, nil, "copy replaces the active profile's values")
P.SetMain("Raid 2")
eq(P.Main(), "Raid 2", "main")
P.Delete("Raid 2")
eq(db.profiles["Raid 2"] ~= nil, true, "the main profile is not deleted")
P.UseEverywhere("Default")
eq(db.chars.b.profile, "Default", "every character switches")
eq(P.Main(), "Default", "and it becomes main")
P.Delete("Raid 2")
eq(db.profiles["Raid 2"], nil, "delete")
db.profiles.Raid.ttsVolume = 5
P.Reset("Raid")
eq(db.profiles.Raid.ttsVolume, nil, "reset")

local name, alerts = P.Import(hostile, true)
eq(name, "Imported", "import creates a profile")
eq(alerts, 2, "and imports its alerts")
eq(imported, "alert:Two;\nalert:Three;", "passing only the alert lines")
imported = nil
name = P.Import(hostile, false)
eq(name, "Imported 2", "a second import gets its own name")
eq(imported, nil, "alerts are skipped when not wanted")
eq(P.ExportActive(true):find("[alerts]\nalert:One;", 1, true) ~= nil, true, "export with data carries the alerts")
eq(P.ExportActive(true):find("[aurasounds]\naurasound:1;", 1, true) ~= nil, true, "and the aura sounds")
P.Import(P.ExportActive(true), true)
eq(importedSounds, "aurasound:1;", "aura sound lines are passed on their own")
P.Import(P.ExportActive(true) .. "\n[pace]\npace:1;time:30;health:80;", true)
eq(importedSounds, "aurasound:1;", "an old [pace] section is dropped, not read as aura sounds")

print(("test-profiles: %d checks passed"):format(checks))
