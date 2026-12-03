-- RaidListWindow.lua: the small Raid List window (/raidlist): how many of each consumable on the list you carry, red at none, + to add one, right-click to remove.
local _, RT = ...

local RaidList = RT.RaidList
local T = RT.THEME
local Solid, Font = RT.Solid, RT.Font

local WIDTH = 260
local HEAD_H, ROW_H, ADD_H = 32, 24, 30
local PAD, ICON, GAP = 10, 18, 6
local TEXT_SIZE, SMALL_SIZE = 12, 11
local MAX_ROWS = 30
local LAST_BAG = 5
local ICON_CROP = 0.08
local QUESTION_ICON = 134400
local GOOD = { r = 0.184, g = 0.824, b = 0.478 }
local BAD = { r = 1, g = 0.373, b = 0.373 }
local FIELD = { r = 0.169, g = 0.180, b = 0.192 }

local TEXT_TITLE = "Raid List"
local TEXT_ADD, TEXT_CLOSE = "+", "X"
local TEXT_ADD_HINT = "Type an item ID or name and press Enter, or drop an item on the list."
local TEXT_ITEM = "Item %d"
local TEXT_COUNT = "%d"
local TEXT_EMPTY = "Nothing on the list. Press + to add an item."
local TEXT_ROW_HELP = "Right-click to remove it from the list."
local TEXT_ID_LABEL = "Item ID or name"
local TEXT_NOT_FOUND = "Couldn't find an item \"%s\". Type its item ID, or carry one in your bags and type its name."

local frame, rows, addBox, empty
local requested = {}

local function Name(entry)
    if entry.name then return entry.name end
    local name = C_Item.GetItemNameByID(entry.item)
    if name then return name end
    if not requested[entry.item] then
        requested[entry.item] = true
        C_Item.RequestLoadItemDataByID(entry.item)
    end
    return TEXT_ITEM:format(entry.item)
end

local function Refresh()
    if not (frame and frame:IsShown()) then return end
    local list = RaidList.Entries()
    for i = 1, MAX_ROWS do
        local row, entry = rows[i], list[i]
        row:SetShown(entry ~= nil)
        if entry then
            local have = RaidList.Count(entry)
            local colour = have > 0 and GOOD or BAD
            row.entry, row.index = entry, i
            row.icon:SetTexture(C_Item.GetItemIconByID(RaidList.Items(entry)[1]) or QUESTION_ICON)
            row.name:SetText(Name(entry))
            row.count:SetText(TEXT_COUNT:format(have))
            row.name:SetTextColor(colour.r, colour.g, colour.b)
            row.count:SetTextColor(colour.r, colour.g, colour.b)
        end
    end
    local shown = math.min(#list, MAX_ROWS)
    empty:SetShown(shown == 0)
    local listH = math.max(shown, 1) * ROW_H
    frame:SetHeight(HEAD_H + PAD / 2 + listH + (addBox:IsShown() and ADD_H or 0) + PAD)
end

local function AddFromCursor()
    local kind, id = GetCursorInfo()
    if kind ~= "item" then return end
    ClearCursor()
    RaidList.Add(id)
end

local function FindItem(text)
    local id = tonumber(text) or tonumber(text:match("item:(%d+)"))
    if id then return C_Item.DoesItemExistByID(id) and id end
    id = C_Item.GetItemInfoInstant(text)
    if id then return id end
    local wanted = text:lower()
    for bag = 0, LAST_BAG do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local found = C_Container.GetContainerItemID(bag, slot)
            local name = found and C_Item.GetItemNameByID(found)
            if name and name:lower() == wanted then return found end
        end
    end
end

local function AddTyped(box)
    local text = strtrim(box:GetText())
    box:SetText("")
    if text == "" then return end
    local id = FindItem(text)
    if id then RaidList.Add(id) else RT.Print(TEXT_NOT_FOUND:format(text)) end
end

local function RowEnter(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    local id = RaidList.Items(row.entry)[1]
    if row.entry.items then
        GameTooltip:SetText(Name(row.entry), T.fg.r, T.fg.g, T.fg.b)
    else
        GameTooltip:SetItemByID(id)
    end
    GameTooltip:AddLine(TEXT_ROW_HELP, T.muted.r, T.muted.g, T.muted.b, true)
    GameTooltip:Show()
end

local function NewRow(i)
    local row = CreateFrame("Button", nil, frame)
    row:SetPoint("TOPLEFT", PAD, -(HEAD_H + PAD / 2 + (i - 1) * ROW_H))
    row:SetPoint("RIGHT", -PAD, 0)
    row:SetHeight(ROW_H)
    row:RegisterForClicks("RightButtonUp")
    row.hover = Solid(row, "BACKGROUND", T.fg, 0.05)
    row.hover:SetAllPoints()
    row.hover:Hide()
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON, ICON)
    row.icon:SetPoint("LEFT")
    row.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    row.count = Font(row, TEXT_SIZE)
    row.count:SetPoint("RIGHT")
    row.name = Font(row, TEXT_SIZE)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
    row.name:SetPoint("RIGHT", row.count, "LEFT", -GAP, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row:SetScript("OnClick", function(self) RaidList.Remove(self.index) end)
    row:SetScript("OnEnter", function(self)
        self.hover:Show()
        RowEnter(self)
    end)
    row:SetScript("OnLeave", function(self)
        self.hover:Hide()
        GameTooltip:Hide()
    end)
    row:SetScript("OnReceiveDrag", AddFromCursor)
    return row
end

local function Scale()
    return frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local function SavePosition()
    local s = RT.Settings().raidList
    local x, y = frame:GetCenter()
    local ux, uy = UIParent:GetCenter()
    s.x, s.y = math.floor(x * Scale() - ux + 0.5), math.floor(y * Scale() - uy + 0.5)
end

local function Place()
    local s = RT.Settings().raidList
    frame:SetScale(s.scale / 100)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", s.x / Scale(), s.y / Scale())
end

local function Build()
    frame = CreateFrame("Frame", "ForeverRaidToolsRaidList", UIParent)
    frame:SetSize(WIDTH, HEAD_H + ROW_H + PAD)
    Place()
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
    end)
    frame:SetScript("OnReceiveDrag", AddFromCursor)
    frame:SetScript("OnMouseUp", AddFromCursor)
    Solid(frame, "BACKGROUND", T.bg, 0.96):SetAllPoints()
    RT.Border(frame, { r = 0, g = 0, b = 0 })

    local title = Font(frame, TEXT_SIZE + 2)
    title:SetPoint("TOPLEFT", PAD, -(HEAD_H - TEXT_SIZE - 2) / 2)
    title:SetText(TEXT_TITLE)
    local close = RT.Button(frame, TEXT_CLOSE, 22, 22, function() frame:Hide() end, true)
    close:SetPoint("TOPRIGHT", -GAP, -GAP)
    local add = RT.Button(frame, TEXT_ADD, 22, 22, function()
        addBox:SetShown(not addBox:IsShown())
        if addBox:IsShown() then addBox:SetFocus() end
        Refresh()
    end)
    add:SetPoint("RIGHT", close, "LEFT", -GAP, 0)
    RT.Tooltip(add, TEXT_ADD_HINT)
    local rule = Solid(frame, "ARTWORK", T.line, 1)
    rule:SetPoint("TOPLEFT", 0, -HEAD_H)
    rule:SetPoint("TOPRIGHT", 0, -HEAD_H)
    rule:SetHeight(1)

    rows = {}
    for i = 1, MAX_ROWS do rows[i] = NewRow(i) end
    empty = Font(frame, SMALL_SIZE, nil, T.muted)
    empty:SetPoint("TOPLEFT", PAD, -(HEAD_H + PAD))
    empty:SetPoint("RIGHT", -PAD, 0)
    empty:SetJustifyH("LEFT")
    empty:SetText(TEXT_EMPTY)

    addBox = RT.NewEditBox(frame, { inset = GAP, border = T.line, fill = FIELD })
    addBox:SetPoint("BOTTOMLEFT", PAD, PAD)
    addBox:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    addBox:SetHeight(ADD_H - GAP)
    addBox:SetFont(RT.UIFontPath(), TEXT_SIZE, "")
    addBox:SetTextColor(T.fg.r, T.fg.g, T.fg.b)
    local label = Font(addBox, TEXT_SIZE, nil, T.muted)
    label:SetPoint("LEFT", GAP, 0)
    label:SetText(TEXT_ID_LABEL)
    addBox:SetScript("OnTextChanged", function(self) label:SetShown(self:GetText() == "") end)
    addBox:SetScript("OnEnterPressed", AddTyped)
    addBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        self:Hide()
        Refresh()
    end)
    addBox:Hide()

    frame:SetScript("OnShow", Refresh)
    frame:RegisterEvent("BAG_UPDATE_DELAYED")
    frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    frame:RegisterEvent("BANKFRAME_OPENED")
    frame:SetScript("OnEvent", Refresh)
end

function RaidList.Show()
    if not frame then Build() end
    frame:Show()
    Refresh()
end

function RaidList.Toggle()
    if frame and frame:IsShown() then frame:Hide() else RaidList.Show() end
end

RT.Listen("RaidListChanged", Refresh)
RT.Listen("SettingsChanged", function()
    if frame then Place() end
end)
RT.Listen("ProfileChanged", Refresh)
RT.OnReady(function()
    SLASH_FOREVERRAIDLIST1 = "/raidlist"
    SlashCmdList.FOREVERRAIDLIST = RaidList.Toggle
end)
