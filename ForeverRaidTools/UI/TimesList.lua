-- TimesList.lua: the reminder editor's list of trigger times: a row per time with a remove button, and a box that adds more.
local _, RT = ...

local Alerts, UI = RT.Alerts, RT.UI
local Paint, Label, Button, Well = UI.Paint, UI.Label, UI.Button, UI.Well
local STUDIO, RULE, INK, MUTE = UI.STUDIO, UI.RULE, UI.INK, UI.MUTE
local GAP = UI.GAP

local ROW_HEIGHT = 24
local ROW_PAD = 10
local STRIPE_ALPHA = 0.04
local REMOVE_SIZE = 20
local BOX_WIDTH = 220

local TEXT_ROW = "%s s"
local TEXT_REMOVE = "x"
local TEXT_ADD = "Add"
local TEXT_NONE = "No times yet. Type one below and press Add."
local TEXT_HINT = "45, 1:30, or several: 18, 68, 128"
local TEXT_MORE = "Scroll for %d more"

function UI.TimesList(parent, width, shown)
    local list = CreateFrame("Frame", nil, parent)
    list:SetSize(width, shown * ROW_HEIGHT + 2 + GAP + UI.BUTTON_HEIGHT)
    local times, onChange = {}, nil
    local offset = 0

    local field = CreateFrame("Frame", nil, list, "BackdropTemplate")
    field.flat = true
    field:SetPoint("TOPLEFT")
    field:SetSize(width, shown * ROW_HEIGHT + 2)
    Paint(field, STUDIO, RULE)
    local none = Label(field, UI.BODY_SIZE, MUTE)
    none:SetPoint("TOPLEFT", ROW_PAD, -6)
    none:SetText(TEXT_NONE)
    local more = Label(field, UI.SMALL_SIZE, MUTE)
    more:SetPoint("BOTTOMRIGHT", -REMOVE_SIZE - ROW_PAD * 2, 6)

    local function Changed(new)
        onChange(new)
        list:Refresh()
    end

    local rows = {}
    for i = 1, shown do
        local row = CreateFrame("Frame", nil, field)
        row:SetPoint("TOPLEFT", 1, -1 - (i - 1) * ROW_HEIGHT)
        row:SetPoint("RIGHT", -1, 0)
        row:SetHeight(ROW_HEIGHT)
        if i % 2 == 0 then
            local stripe = row:CreateTexture(nil, "BACKGROUND")
            stripe:SetAllPoints()
            stripe:SetColorTexture(1, 1, 1, STRIPE_ALPHA)
        end
        row.time = Label(row, UI.BODY_SIZE, INK)
        row.time:SetPoint("LEFT", ROW_PAD, 0)
        row.clock = Label(row, UI.BODY_SIZE, MUTE)
        row.clock:SetPoint("LEFT", ROW_PAD + 90, 0)
        local remove = CreateFrame("Button", nil, row)
        remove:SetSize(REMOVE_SIZE, REMOVE_SIZE)
        remove:SetPoint("RIGHT", -ROW_PAD, 0)
        local x = Label(remove, UI.BODY_SIZE + 2, UI.BAD)
        x:SetPoint("CENTER", 0, 1)
        x:SetText(TEXT_REMOVE)
        remove:SetScript("OnClick", function()
            local new = {}
            for _, t in ipairs(times) do
                if t ~= row.value then new[#new + 1] = t end
            end
            Changed(new)
        end)
        rows[i] = row
    end
    field:EnableMouseWheel(true)
    field:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta
        list:Refresh()
    end)

    local well = Well(list)
    well:SetWidth(BOX_WIDTH)
    well:SetPoint("TOPLEFT", field, "BOTTOMLEFT", 0, -GAP)
    local box = well.box
    local hint = Label(well, UI.SMALL_SIZE, MUTE)
    hint:SetPoint("LEFT", 8, 0)
    hint:SetText(TEXT_HINT)
    local function Add()
        local added = Alerts.Times(box:GetText())
        box:SetText("")
        box:ClearFocus()
        if #added == 0 then return end
        local seen, new = {}, {}
        for _, t in ipairs(times) do seen[t] = true; new[#new + 1] = t end
        for _, t in ipairs(added) do
            if not seen[t] then seen[t] = true; new[#new + 1] = t end
        end
        table.sort(new)
        Changed(new)
    end
    box:SetScript("OnEnterPressed", Add)
    box:SetScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
    list.add = Button(list, TEXT_ADD, true, Add)
    list.add:SetPoint("LEFT", well, "RIGHT", GAP, 0)

    function list:Refresh()
        offset = math.max(0, math.min(offset, #times - shown))
        for i = 1, shown do
            local row, t = rows[i], times[offset + i]
            row:SetShown(t ~= nil)
            if t then
                row.value = t
                row.time:SetText(TEXT_ROW:format(t))
                row.clock:SetText(UI.Clock(t))
            end
        end
        none:SetShown(#times == 0)
        more:SetShown(#times > shown + offset)
        more:SetText(TEXT_MORE:format(#times - shown - offset))
    end

    function list:Edit(current, changed)
        if current ~= times then offset = 0 end
        times, onChange = current, changed
        self:Refresh()
    end

    return list
end
