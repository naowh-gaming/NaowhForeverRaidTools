-- Assignments.lua: plans that split the raid into named teams and write the result into the loaded raid reminders as assign lines.
local _, RT = ...

local Assignments = {}
RT.Assignments = Assignments

local Notes, Store, Display = RT.Notes, RT.Store, RT.Display

local METHODS = { "By group", "Balanced", "Melee and ranged" }
local RANGED_CLASS = { HUNTER = true, MAGE = true, WARLOCK = true, PRIEST = true }
local BUCKET = { tank = 1, healer = 2, melee = 3, ranged = 4 }
local NEW_PLAN = { name = "New plan", method = "By group", teams = "Left, Right", skipTanks = false }
local PULL_SECONDS = 8
local SAMPLE = {
    { name = "grimtusk stone", role = "tank", subgroup = 1 }, { name = "ironhide vale", role = "tank", subgroup = 2 },
    { name = "lumiel dawn", role = "healer", subgroup = 1 }, { name = "rainmoot ash", role = "healer", subgroup = 2 },
    { name = "brisa kestrel", role = "healer", subgroup = 3 }, { name = "quillon reed", role = "melee", subgroup = 1 },
    { name = "sorrel thorn", role = "melee", subgroup = 2 }, { name = "calder dusk", role = "melee", subgroup = 3 },
    { name = "wren hollow", role = "melee", subgroup = 4 }, { name = "sablewood skywolf", role = "ranged", subgroup = 1 },
    { name = "tamsin frost", role = "ranged", subgroup = 2 }, { name = "orrin gale", role = "ranged", subgroup = 3 },
    { name = "maeve ember", role = "ranged", subgroup = 4 }, { name = "quillon marsh", role = "ranged", subgroup = 4 },
}

local TEXT_NO_RAID = "Join a raid first: a plan is filled from the raid you are in."
local TEXT_NO_SET = "Load one of your own raid notes first. The teams are written into it."
local TEXT_NO_TEAMS = "Give the plan at least one team name."
local TEXT_DONE = "%s: %d raiders in %d teams, written to the loaded raid note. Type /frt send to share it."

Assignments.METHODS = METHODS

local function Clean(value)
    return (value:gsub("[;:\r\n]", " "):match("^%s*(.-)%s*$"))
end

local function Proper(name)
    return (name:gsub("(%a)(%w*)", function(first, rest) return first:upper() .. rest end))
end

function Assignments.Labels(text)
    local labels = {}
    for label in (text or ""):gmatch("[^,]+") do
        label = Clean(label)
        if label ~= "" then labels[#labels + 1] = label end
    end
    return labels
end

function Assignments.Teams(roster, plan)
    local labels = Assignments.Labels(plan.teams)
    local teams = {}
    for i = 1, #labels do teams[i] = { label = labels[i], members = {} } end
    if #teams == 0 then return teams end

    local pool = {}
    for i = 1, #roster do
        if not (plan.skipTanks and roster[i].role == "tank") then pool[#pool + 1] = roster[i] end
    end
    if plan.method == "By group" then
        local groups, seen = {}, {}
        for i = 1, #pool do
            local subgroup = pool[i].subgroup
            if not seen[subgroup] then
                seen[subgroup] = true
                groups[#groups + 1] = subgroup
            end
        end
        table.sort(groups)
        for i = 1, #groups do seen[groups[i]] = math.ceil(i * #teams / #groups) end
        for i = 1, #pool do table.insert(teams[seen[pool[i].subgroup]].members, pool[i]) end
    elseif plan.method == "Melee and ranged" then
        for i = 1, #pool do
            local back = pool[i].role == "ranged" or pool[i].role == "healer"
            table.insert(teams[back and math.min(2, #teams) or 1].members, pool[i])
        end
    else
        table.sort(pool, function(a, b)
            if a.role ~= b.role then return BUCKET[a.role] < BUCKET[b.role] end
            return a.name < b.name
        end)
        for i = 1, #pool do table.insert(teams[(i - 1) % #teams + 1].members, pool[i]) end
    end
    return teams
end

function Assignments.Names(team, roster)
    local firsts = {}
    for i = 1, #roster do
        local first = roster[i].name:match("^%S+")
        firsts[first] = (firsts[first] or 0) + 1
    end
    local names = {}
    for i = 1, #team.members do
        local name = team.members[i].name
        local first = name:match("^%S+")
        names[i] = Proper(firsts[first] > 1 and name or first)
    end
    return names
end

function Assignments.Lines(plan, teams, roster)
    local lines = {}
    for i = 1, #teams do
        if #teams[i].members > 0 then
            lines[#lines + 1] = ("assign:%s - %s;tag:%s;"):format(Clean(plan.name), teams[i].label,
                table.concat(Assignments.Names(teams[i], roster), " "))
        end
    end
    return lines
end

function Assignments.Apply(text, plan, lines)
    local prefix = "assign:" .. Clean(plan.name) .. " - "
    local old = "assign:" .. Clean(plan.written or plan.name) .. " - "
    local kept = {}
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        if line:sub(1, #prefix) ~= prefix and line:sub(1, #old) ~= old then kept[#kept + 1] = line end
    end
    while kept[#kept] == "" do kept[#kept] = nil end
    for i = 1, #lines do kept[#kept + 1] = lines[i] end
    return table.concat(kept, "\n") .. "\n"
end

function Assignments.Roster()
    if not IsInRaid() then return SAMPLE, true end
    local roster = RT.Roster()
    for i = 1, #roster do
        local unit = "raid" .. roster[i].index
        local _, classFile = UnitClass(unit)
        local role = UnitGroupRolesAssigned(unit)
        roster[i].role = role == "TANK" and "tank" or role == "HEALER" and "healer" or RANGED_CLASS[classFile] and "ranged" or "melee"
    end
    return roster, false
end

function Assignments.List()
    return RT.DB().assignments
end

function Assignments.Add()
    local plan = {}
    for key, value in pairs(NEW_PLAN) do plan[key] = value end
    table.insert(Assignments.List(), plan)
    return plan
end

function Assignments.Remove(plan)
    local list = Assignments.List()
    for i = 1, #list do
        if list[i] == plan then
            table.remove(list, i)
            return
        end
    end
end

function Assignments.Run(plan)
    if not IsInRaid() then
        RT.Print(TEXT_NO_RAID)
        return
    end
    local id = Store.LoadedID("shared")
    local note = id and Store.Get("shared", id)
    if not note then
        RT.Print(TEXT_NO_SET)
        return
    end
    local roster = Assignments.Roster()
    local teams = Assignments.Teams(roster, plan)
    if #teams == 0 then
        RT.Print(TEXT_NO_TEAMS)
        return
    end
    local lines = Assignments.Lines(plan, teams, roster)
    local count = 0
    for i = 1, #teams do count = count + #teams[i].members end
    Store.Save("shared", id, note.name, Assignments.Apply(note.text, plan, lines))
    plan.written = plan.name
    RT.Print(TEXT_DONE:format(plan.name, count, #lines))
end

function Assignments.Mine()
    local me, ignore = RT.Engine.Me(), RT.Settings().ignoreEveryone
    local lines = {}
    for _, text in ipairs({ Store.PersonalText() or "", Store.SharedText() or "" }) do
        local assigns = Notes.Parse(text).assigns
        for i = 1, #assigns do
            if Notes.Matches(assigns[i].tag, me, ignore) then lines[#lines + 1] = assigns[i].text end
        end
    end
    return lines
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function()
    if not (RT.Settings().assignments.onPull and RT.InRaidInstance()) then return end
    local lines = Assignments.Mine()
    if #lines > 0 then Display.Notice(table.concat(lines, "\n"), PULL_SECONDS) end
end)

RT.OnReady(function() events:RegisterEvent("START_PLAYER_COUNTDOWN") end)
