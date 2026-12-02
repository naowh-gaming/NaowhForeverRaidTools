-- AssignmentsPage.lua: the Assignments screen: the list of team plans, the plan editor and a preview of the teams.
local _, RT = ...

local Assignments, UI = RT.Assignments, RT.UI
local Paint, Label, Button, Well = UI.Paint, UI.Label, UI.Button, UI.Well
local PANEL, PANEL2, RAISED, RULE, INK, MUTE, AIR = UI.PANEL, UI.PANEL2, UI.RAISED, UI.RULE, UI.INK, UI.MUTE, UI.AIR
local PAD, GAP = UI.PAD, UI.GAP

local CONTENT_TOP = PAD
local PANEL_PAD = 12
local ROW_HEIGHT, MAX_ROWS = 30, 10
local NAME_WIDTH, METHOD_WIDTH, TEAMS_WIDTH = 220, 170, 220
local LABEL_HEIGHT = UI.SMALL_SIZE + 5

local LEAD = "Split the raid into teams for a mechanic. The teams are written into your raid note and travel with it."
local TEXT_PLANS, TEXT_PLAN, TEXT_PREVIEW = "PLANS", "PLAN", "TEAMS RIGHT NOW"
local TEXT_SAMPLE = "TEAMS WITH A SAMPLE RAID (JOIN A RAID TO SEE YOURS)"
local TEXT_NEW, TEXT_DELETE, TEXT_RUN = "New plan", "Delete", "Assign now"
local TEXT_CONFIRM_DELETE = "Delete this plan?"
local TEXT_NAME, TEXT_METHOD, TEXT_TEAMS = "NAME", "HOW TO SPLIT", "TEAM NAMES, WITH COMMAS"
local TEXT_SKIP_TANKS = "Leave tanks out"
local TEXT_NONE = "No plans yet. Press New plan to make one."
local TEXT_NO_TEAMS = "Give the plan at least one team name."
local TEXT_TEAM = "|cffffc83d%s|r  (%d)\n%s"
local TEXT_EMPTY_TEAM = "nobody"
local TEXT_TOO_MANY = "Only the first %d plans are listed."
local TEXT_RUN_NOTE = "Assign now writes one line per team into the loaded raid note, replacing this plan's earlier lines. Each raider sees their team on a ready check and on the pull timer."
local METHOD_HELP = {
    ["By group"] = "Raid groups are shared out in order: with two teams, the lower half of the groups is the first team.",
    ["Balanced"] = "Tanks, healers, melee and ranged are each dealt out evenly across the teams.",
    ["Melee and ranged"] = "Melee and tanks go to the first team, ranged and healers to the second.",
}

local function Store()
    return RT.Settings().assignments
end

local GROUP = { title = "EVERYONE", rows = {
    { "toggle", "onPull", "Show my assignment on the pull timer" },
} }

local page, rows, editor, none, nameBox, teamsBox, method, skipTanks, deleteButton, help, previewHead, preview
local controls = {}
local selected

local function RenderPreview()
    local roster, sample = Assignments.Roster()
    local teams = Assignments.Teams(roster, selected)
    local blocks = {}
    for i = 1, #teams do
        local names = Assignments.Names(teams[i], roster)
        blocks[i] = TEXT_TEAM:format(teams[i].label, #names, #names > 0 and table.concat(names, ", ") or TEXT_EMPTY_TEAM)
    end
    previewHead:SetText(sample and TEXT_SAMPLE or TEXT_PREVIEW)
    preview:SetText(#blocks > 0 and table.concat(blocks, "\n\n") or TEXT_NO_TEAMS)
end

local function Refresh()
    for i = 1, #controls do controls[i].control:SetValue(Store()[controls[i].key]) end
    local list = Assignments.List()
    local found = false
    for i = 1, #list do
        if list[i] == selected then found = true end
    end
    if not found then selected = list[1] end
    for i = 1, MAX_ROWS do
        local row, plan = rows[i], list[i]
        row:SetShown(plan ~= nil)
        if plan then
            row.plan = plan
            row.name:SetText(plan.name)
            row.tag:SetText(plan.method:upper())
            local on = plan == selected
            Paint(row, on and RAISED or PANEL, on and AIR or PANEL)
        end
    end
    rows.more:SetShown(#list > MAX_ROWS)
    none:SetShown(not selected)
    editor:SetShown(selected ~= nil)
    if not selected then return end
    if not nameBox:HasFocus() then nameBox:SetText(selected.name) end
    if not teamsBox:HasFocus() then teamsBox:SetText(selected.teams) end
    method:SetValue(selected.method)
    skipTanks:SetValue(selected.skipTanks)
    help:SetText(METHOD_HELP[selected.method])
    RenderPreview()
end

local function Select(plan)
    nameBox:ClearFocus()
    teamsBox:ClearFocus()
    selected = plan
    Refresh()
end

local function BuildList(y)
    local panel = CreateFrame("Frame", nil, page, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", PAD, -y)
    panel:SetPoint("BOTTOMLEFT", PAD, PAD)
    panel:SetWidth(UI.GROUP_WIDTH)
    Paint(panel, PANEL2, RULE)
    local heading = Label(panel, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    heading:SetText(TEXT_PLANS)
    local top = PANEL_PAD + UI.BODY_SIZE + GAP * 2
    rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, panel, "BackdropTemplate")
        row:SetPoint("TOPLEFT", PANEL_PAD, -(top + (i - 1) * (ROW_HEIGHT + 2)))
        row:SetPoint("RIGHT", -PANEL_PAD, 0)
        row:SetHeight(ROW_HEIGHT)
        row.tag = Label(row, UI.SMALL_SIZE, MUTE)
        row.tag:SetPoint("RIGHT", -10, 0)
        row.name = Label(row, UI.BODY_SIZE, INK)
        row.name:SetPoint("LEFT", 10, 0)
        row.name:SetPoint("RIGHT", row.tag, "LEFT", -GAP, 0)
        row.name:SetWordWrap(false)
        row:SetScript("OnClick", function(self) Select(self.plan) end)
        rows[i] = row
    end
    rows.more = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    rows.more:SetPoint("BOTTOMRIGHT", -PANEL_PAD, PANEL_PAD + 6)
    rows.more:SetText(TEXT_TOO_MANY:format(MAX_ROWS))
    local new = Button(panel, TEXT_NEW, true, function() Select(Assignments.Add()) end)
    new:SetPoint("BOTTOMLEFT", PANEL_PAD, PANEL_PAD)
end

local function BuildEditor()
    local left = PAD + UI.GROUP_STEP
    none = Label(page, UI.BODY_SIZE, MUTE)
    none:SetPoint("TOPLEFT", left, -CONTENT_TOP)
    none:SetText(TEXT_NONE)
    editor = CreateFrame("Frame", nil, page, "BackdropTemplate")
    editor:SetPoint("TOPLEFT", left, -CONTENT_TOP)
    editor:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    Paint(editor, PANEL2, RULE)
    local heading = Label(editor, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    heading:SetText(TEXT_PLAN)

    local captionY = PANEL_PAD + UI.BODY_SIZE + GAP * 2
    local y = captionY + LABEL_HEIGHT
    local methodX = PANEL_PAD + NAME_WIDTH + GAP
    local teamsX = methodX + METHOD_WIDTH + GAP
    local function Caption(text, x)
        local label = Label(editor, UI.SMALL_SIZE, MUTE)
        label:SetPoint("TOPLEFT", x, -captionY)
        label:SetText(text)
    end
    Caption(TEXT_NAME, PANEL_PAD)
    Caption(TEXT_METHOD, methodX)
    Caption(TEXT_TEAMS, teamsX)
    local nameWell = Well(editor)
    nameWell:SetWidth(NAME_WIDTH)
    nameWell:SetPoint("TOPLEFT", PANEL_PAD, -y)
    nameBox = nameWell.box
    nameBox:SetScript("OnEditFocusLost", function()
        local name = strtrim(nameBox:GetText())
        if name ~= "" then selected.name = name end
        Refresh()
    end)
    method = UI.Dropdown(editor, Assignments.METHODS, nil, function(value)
        selected.method = value
        Refresh()
    end)
    method:SetWidth(METHOD_WIDTH)
    method:SetPoint("TOPLEFT", methodX, -y)
    local teamsWell = Well(editor)
    teamsWell:SetWidth(TEAMS_WIDTH)
    teamsWell:SetPoint("TOPLEFT", teamsX, -y)
    teamsBox = teamsWell.box
    teamsBox:SetScript("OnEditFocusLost", function()
        selected.teams = strtrim(teamsBox:GetText())
        Refresh()
    end)

    y = y + UI.BUTTON_HEIGHT + GAP * 2
    help = Label(editor, UI.SMALL_SIZE + 1, MUTE)
    help:SetPoint("TOPLEFT", PANEL_PAD, -y)
    help:SetPoint("RIGHT", -PANEL_PAD, 0)
    y = y + UI.SMALL_SIZE + GAP * 3
    skipTanks = UI.Toggle(editor, function(value)
        selected.skipTanks = value
        Refresh()
    end)
    skipTanks:SetPoint("TOPLEFT", PANEL_PAD, -y)
    local skipLabel = Label(editor, UI.BODY_SIZE, INK)
    skipLabel:SetPoint("LEFT", skipTanks, "RIGHT", GAP + 2, 0)
    skipLabel:SetText(TEXT_SKIP_TANKS)

    y = y + UI.BUTTON_HEIGHT + GAP
    local run = Button(editor, TEXT_RUN, true, function()
        nameBox:ClearFocus()
        teamsBox:ClearFocus()
        Assignments.Run(selected)
    end)
    run:SetPoint("TOPLEFT", PANEL_PAD, -y)
    deleteButton = Button(editor, TEXT_DELETE, false, function()
        local plan = selected
        UI.Confirm(TEXT_CONFIRM_DELETE, function()
            Assignments.Remove(plan)
            Select(nil)
        end)
    end)
    deleteButton.fixed = true
    deleteButton:SetWidth(80)
    deleteButton:SetPoint("LEFT", run, "RIGHT", GAP, 0)
    local runNote = Label(editor, UI.SMALL_SIZE + 1, MUTE)
    runNote:SetPoint("TOPLEFT", run, "BOTTOMLEFT", 0, -GAP * 2)
    runNote:SetPoint("RIGHT", editor, "RIGHT", -PANEL_PAD, 0)
    runNote:SetText(TEXT_RUN_NOTE)

    y = y + UI.BUTTON_HEIGHT + GAP * 2 + (UI.SMALL_SIZE + 4) * 2 + GAP * 3
    previewHead = Label(editor, UI.BODY_SIZE, INK)
    previewHead:SetPoint("TOPLEFT", PANEL_PAD, -y)
    preview = Label(editor, UI.BODY_SIZE, INK)
    preview:SetPoint("TOPLEFT", previewHead, "BOTTOMLEFT", 0, -GAP * 2)
    preview:SetPoint("RIGHT", editor, "RIGHT", -PANEL_PAD, 0)
    preview:SetSpacing(3)
end

local function Build(parent)
    page = parent
    local panel = UI.BuildGroup(page, GROUP, Store, controls)
    panel:SetPoint("TOPLEFT", PAD, -CONTENT_TOP)
    BuildList(CONTENT_TOP + panel:GetHeight() + GAP * 2)
    BuildEditor()
end

RT.Window.AddPage("assignments", "Assignments", { lead = LEAD, Build = Build, Show = Refresh })
RT.Listen("ProfileChanged", function()
    if page and page:IsShown() then Refresh() end
end)
