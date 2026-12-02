-- test-assignments.lua: checks how a plan splits a roster into teams and how the teams are written into a reminder set.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local env = setmetatable({
    CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end,
}, { __index = _G })
local RT = { Notes = {}, Store = {}, Display = {}, OnReady = function() end }
local chunk = assert(loadfile("ForeverRaidTools/Core/Assignments.lua"))
setfenv(chunk, env)
chunk("ForeverRaidTools", RT)
local A = RT.Assignments

local roster = {
    { name = "grimtusk stone", role = "tank", subgroup = 1 },
    { name = "ironhide vale", role = "tank", subgroup = 2 },
    { name = "lumiel dawn", role = "healer", subgroup = 1 },
    { name = "rainmoot ash", role = "healer", subgroup = 3 },
    { name = "quillon reed", role = "melee", subgroup = 2 },
    { name = "sorrel thorn", role = "melee", subgroup = 4 },
    { name = "tamsin frost", role = "ranged", subgroup = 3 },
    { name = "quillon marsh", role = "ranged", subgroup = 4 },
}
local function Show(teams)
    local out = {}
    for i = 1, #teams do out[i] = teams[i].label .. "=" .. table.concat(A.Names(teams[i], roster), ",") end
    return table.concat(out, " | ")
end

eq(table.concat(A.Labels(" Left , Right;x,, "), "/"), "Left/Right x", "team names are trimmed and cleaned")
eq(#A.Labels(nil), 0, "no team names")

eq(Show(A.Teams(roster, { method = "By group", teams = "Left, Right" })),
    "Left=Grimtusk,Ironhide,Lumiel,Quillon Reed | Right=Rainmoot,Sorrel,Tamsin,Quillon Marsh", "groups 1-2 left, 3-4 right")
eq(Show(A.Teams(roster, { method = "By group", teams = "Left, Right", skipTanks = true })),
    "Left=Lumiel,Quillon Reed | Right=Rainmoot,Sorrel,Tamsin,Quillon Marsh", "tanks left out")
eq(Show(A.Teams(roster, { method = "Balanced", teams = "A, B" })),
    "A=Grimtusk,Lumiel,Quillon Reed,Quillon Marsh | B=Ironhide,Rainmoot,Sorrel,Tamsin", "one of each role per team")
eq(Show(A.Teams(roster, { method = "Melee and ranged", teams = "Front, Back, Spare" })),
    "Front=Grimtusk,Ironhide,Quillon Reed,Sorrel | Back=Lumiel,Rainmoot,Tamsin,Quillon Marsh | Spare=", "melee in front")
eq(Show(A.Teams(roster, { method = "Melee and ranged", teams = "All" })),
    "All=Grimtusk,Ironhide,Lumiel,Rainmoot,Quillon Reed,Sorrel,Tamsin,Quillon Marsh", "one team takes everyone")
eq(#A.Teams(roster, { method = "Balanced", teams = "" }), 0, "no teams without names")

local plan = { name = "Shatter: soaks", method = "Melee and ranged", teams = "Front, Back, Spare" }
local lines = A.Lines(plan, A.Teams(roster, plan), roster)
eq(#lines, 2, "an empty team writes no line")
eq(lines[1], "assign:Shatter  soaks - Front;tag:Grimtusk Ironhide Quillon Reed Sorrel;", "the line a team becomes")

local text = "EncounterID:1;Name:a\ntime:5;tag:everyone;text:Hi;\nassign:Shatter  soaks - Old;tag:Nobody;\nassign:Other - Keep;tag:healer;\n\n"
local applied = A.Apply(text, plan, lines)
eq(applied:find("Old", 1, true), nil, "the plan's earlier lines are replaced")
eq(applied:find("assign:Other - Keep;tag:healer;", 1, true) ~= nil, true, "other assign lines stay")
eq(applied:sub(-#lines[2] - 1), lines[2] .. "\n", "new lines go at the end")
eq(A.Apply(applied, plan, lines), applied, "assigning twice changes nothing")
local renamed = { name = "Soaks", written = plan.name, method = plan.method, teams = plan.teams }
eq(A.Apply(applied, renamed, {}):find("Shatter", 1, true), nil, "a renamed plan clears the lines under its old name")

print(("test-assignments: %d checks passed"):format(checks))
