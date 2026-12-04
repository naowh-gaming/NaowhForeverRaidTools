-- OnScreenNote.lua: during a raid boss fight, your lines of the loaded notes as a list on screen.
local _, RT = ...

local OnScreenNote = {}
RT.OnScreenNote = OnScreenNote

local Display = RT.Display

local MAX_LINES = 15
local PHASE = "P%d "
local ICON = "|T%d:0|t "
local SAMPLE_ASSIGNS = { "Tank the boss at the back" }
local SAMPLE_REMINDERS = {
    { phase = 1, time = 45, spellID = 740 },
    { phase = 1, time = 90, text = "Soak {star}" },
    { phase = 2, time = 20, spellID = 22812 },
}

local frame, text, back

function OnScreenNote.Lines(reminders, assigns)
    local list = {}
    for _, r in ipairs(reminders) do
        if r.tag ~= "alert" and r.time >= 0 then list[#list + 1] = r end
    end
    table.sort(list, function(a, b)
        if a.phase ~= b.phase then return a.phase < b.phase end
        return a.time < b.time
    end)
    local lines = {}
    for _, line in ipairs(assigns) do lines[#lines + 1] = line end
    for _, r in ipairs(list) do
        if #lines >= MAX_LINES then break end
        local icon = r.spellID and C_Spell.GetSpellTexture(r.spellID)
        local words = r.text or (r.spellID and C_Spell.GetSpellName(r.spellID)) or ""
        lines[#lines + 1] = (r.phase > 1 and PHASE:format(r.phase) or "") .. RT.RaidTools.Clock(r.time) .. "  "
            .. (icon and ICON:format(icon) or "") .. words
    end
    return lines
end

local function Build()
    if frame then return end
    frame = Display.Anchor("Note")
    text = frame:CreateFontString(nil, "OVERLAY")
    text:SetPoint("TOPLEFT")
    text:SetJustifyH("LEFT")
    back = Display.Backing(frame, text)
end

local function Show(body)
    Build()
    local style = RT.Settings().noteView
    text:SetFont(RT.Media.Font(style.font), style.size, RT.Media.Flags("OUTLINE", style.slug))
    text:SetTextColor(style.colour.r, style.colour.g, style.colour.b)
    text:SetSpacing(style.spacing)
    text:SetText(Display.Marked(body))
    text:SetShown(body ~= "")
    Display.StyleBacking(back, style)
    Display.ShowBacking(back, body ~= "")
end

local function Hide()
    if not frame then return end
    text:Hide()
    Display.ShowBacking(back, false)
end

local function Start(encounterID)
    if not (RT.Settings().noteView.enabled and RT.InRaidInstance()) then return end
    local lines = OnScreenNote.Lines(RT.Engine.Collect(encounterID), RT.Assignments.Mine())
    if #lines > 0 then Show(table.concat(lines, "\n")) end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, encounterID)
    if event == "ENCOUNTER_START" then Start(encounterID) elseif not Display.IsUnlocked("Note") then Hide() end
end)

local function Sample()
    Show(table.concat(OnScreenNote.Lines(SAMPLE_REMINDERS, SAMPLE_ASSIGNS), "\n"))
end

RT.Listen("Unlocked", function()
    if Display.IsUnlocked("Note") then Sample() else Hide() end
end)
RT.Listen("SettingsChanged", function()
    if frame and Display.IsUnlocked("Note") then Sample() end
end)

RT.OnReady(function()
    events:RegisterEvent("ENCOUNTER_START")
    events:RegisterEvent("ENCOUNTER_END")
end)
