-- VersionsPage.lua: the Version Check screen: pick what to check, ask the raid, and read the answers.
local _, RT = ...

local Versions, UI = RT.Versions, RT.UI
local Paint, Label, Button, Well = UI.Paint, UI.Label, UI.Button, UI.Well
local PANEL2, RULE, INK, MUTE = UI.PANEL2, UI.RULE, UI.INK, UI.MUTE
local PAD, GAP = UI.PAD, UI.GAP

local CONTENT_TOP = PAD
local PANEL_PAD = 12
local ROW_HEIGHT = 22
local COLUMN_ROWS, COLUMNS = 20, 2
local WHAT_WIDTH, NAME_WIDTH, VALUE_X = 150, 240, 250
local LABEL_HEIGHT = UI.SMALL_SIZE + 5

local CHOICES = { "NF Raid Tools", "Naowh Forever", "Other addon", "Raid note", "Boss reminder" }
local KINDS = {
    ["NF Raid Tools"] = { kind = "A", name = "ForeverRaidTools" },
    ["Naowh Forever"] = { kind = "A", name = "NaowhForever" },
    ["Other addon"] = { kind = "A", ask = "ADDON FOLDER NAME" },
    ["Raid note"] = { kind = "R", name = "" },
    ["Boss reminder"] = { kind = "E", ask = "REMINDER NAME" },
}
local STATE_COLOUR = { same = UI.GOOD, different = UI.BAD, waiting = MUTE }

local LEAD = "Ask the raid what they have: an addon, the loaded raid note or one boss reminder. Green matches yours."
local TEXT_WHAT = "CHECK"
local TEXT_CHECK = "Check versions"
local TEXT_HIDE = "Hide raiders who match"
local TEXT_EMPTY = "Pick what to check and press Check versions. In a raid the leader or an assistant asks everyone; alone it shows only you."
local TEXT_ALL_MATCH = "Everyone matches."
local TEXT_SUMMARY = "%d of %d match"

local page, what, nameLabel, nameWell, rows, empty, summary, shownCheck
local hideSame = false

local function Render()
    local list = Versions.Rows()
    local shown, same = 0, 0
    for i = 1, #(list or {}) do
        local entry = list[i]
        if entry.state == "same" then same = same + 1 end
        if not (hideSame and entry.state == "same") and shown < #rows then
            shown = shown + 1
            local row = rows[shown]
            local colour = entry.class and RAID_CLASS_COLORS[entry.class] or { r = INK[1], g = INK[2], b = INK[3] }
            row.name:SetText(entry.name)
            row.name:SetTextColor(colour.r, colour.g, colour.b)
            row.value:SetText(entry.value)
            local ink = STATE_COLOUR[entry.state]
            row.value:SetTextColor(ink[1], ink[2], ink[3])
            row:Show()
        end
    end
    for i = shown + 1, #rows do rows[i]:Hide() end
    empty:SetShown(shown == 0)
    empty:SetText(list and TEXT_ALL_MATCH or TEXT_EMPTY)
    summary:SetText(list and TEXT_SUMMARY:format(same, #list) or "")
end

local function ShowName()
    local choice = KINDS[what.value]
    nameLabel:SetShown(choice.ask ~= nil)
    nameWell:SetShown(choice.ask ~= nil)
    nameLabel:SetText(choice.ask or "")
end

-- A check started elsewhere, such as a reminder's right-click menu, shows what it asked for.
local function ShowCurrent()
    local kind, name, id = Versions.Current()
    if not kind or id == shownCheck then return end
    shownCheck = id
    for _, choice in ipairs(CHOICES) do
        local k = KINDS[choice]
        if k.kind == kind and (k.ask or k.name == name) then
            what:SetValue(choice)
            if k.ask then nameWell.box:SetText(name) end
            ShowName()
            return
        end
    end
end

local function OnCheck()
    local choice = KINDS[what.value]
    local name = choice.name or strtrim(nameWell.box:GetText())
    if choice.ask and name == "" then
        nameWell.box:SetFocus()
        return
    end
    Versions.Check(choice.kind, name)
end

local function BuildRows(y)
    local panel = CreateFrame("Frame", nil, page, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", PAD, -y)
    panel:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    Paint(panel, PANEL2, RULE)
    local columnWidth = (UI.PAGE_WIDTH - PAD * 2 - PANEL_PAD * 2) / COLUMNS
    rows = {}
    for i = 1, COLUMN_ROWS * COLUMNS do
        local column, line = math.floor((i - 1) / COLUMN_ROWS), (i - 1) % COLUMN_ROWS
        local row = CreateFrame("Frame", nil, panel)
        row:SetPoint("TOPLEFT", PANEL_PAD + column * columnWidth, -(PANEL_PAD + line * ROW_HEIGHT))
        row:SetSize(columnWidth - GAP * 2, ROW_HEIGHT)
        row.name = Label(row, UI.BODY_SIZE, INK)
        row.name:SetPoint("LEFT")
        row.name:SetWidth(VALUE_X - GAP)
        row.name:SetWordWrap(false)
        row.value = Label(row, UI.BODY_SIZE, MUTE)
        row.value:SetPoint("LEFT", VALUE_X, 0)
        row.value:SetPoint("RIGHT")
        row.value:SetWordWrap(false)
        rows[i] = row
    end
    empty = Label(panel, UI.BODY_SIZE, MUTE)
    empty:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    empty:SetPoint("RIGHT", -PANEL_PAD, 0)
end

local function Build(parent)
    page = parent

    local controlY = CONTENT_TOP + LABEL_HEIGHT
    local whatLabel = Label(page, UI.SMALL_SIZE, MUTE)
    whatLabel:SetPoint("TOPLEFT", PAD, -CONTENT_TOP)
    whatLabel:SetText(TEXT_WHAT)
    what = UI.Dropdown(page, CHOICES, nil, ShowName)
    what:SetWidth(WHAT_WIDTH)
    what:SetPoint("TOPLEFT", PAD, -controlY)
    nameLabel = Label(page, UI.SMALL_SIZE, MUTE)
    nameLabel:SetPoint("TOPLEFT", PAD + WHAT_WIDTH + GAP, -CONTENT_TOP)
    nameWell = Well(page)
    nameWell:SetWidth(NAME_WIDTH)
    nameWell:SetPoint("TOPLEFT", what, "TOPRIGHT", GAP, 0)
    nameWell.box:SetScript("OnEnterPressed", OnCheck)
    local go = Button(page, TEXT_CHECK, true, OnCheck)
    go:SetPoint("TOPLEFT", PAD + WHAT_WIDTH + NAME_WIDTH + GAP * 2, -controlY)
    local hide = UI.Toggle(page, function(value)
        hideSame = value
        Render()
    end)
    hide:SetValue(false)
    hide:SetPoint("LEFT", go, "RIGHT", GAP * 4, 0)
    local hideLabel = Label(page, UI.BODY_SIZE, INK)
    hideLabel:SetPoint("LEFT", hide, "RIGHT", GAP + 2, 0)
    hideLabel:SetText(TEXT_HIDE)
    summary = Label(page, UI.BODY_SIZE, MUTE)
    summary:SetPoint("RIGHT", page, "TOPRIGHT", -PAD, -(controlY + UI.BUTTON_HEIGHT / 2))
    summary:SetJustifyH("RIGHT")

    BuildRows(controlY + UI.BUTTON_HEIGHT + GAP * 2)
    ShowName()
end

RT.Window.AddPage("versions", "Version Check", { lead = LEAD, Build = Build, Show = function()
    ShowCurrent()
    Render()
end })
RT.Listen("VersionsChanged", function()
    if page and page:IsShown() then Render() end
end)
