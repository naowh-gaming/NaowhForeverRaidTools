-- Form.lua: builds a titled panel of labelled settings rows from a table, used by every settings screen.
local _, RT = ...

local UI = RT.UI
local Paint, Label, Button = UI.Paint, UI.Label, UI.Button
local PANEL2, RULE, INK, MUTE = UI.PANEL2, UI.RULE, UI.INK, UI.MUTE
local PAD, GAP = UI.PAD, UI.GAP

local COLUMNS = 3
local GROUP_WIDTH = (UI.PAGE_WIDTH - PAD * 2 - GAP * 2 * (COLUMNS - 1)) / COLUMNS
local GROUP_PAD = 12
local ROW_HEIGHT = 34
local CONTROL_WIDTH = 150
local TOGGLE_WIDTH = 16
local SWATCH_WIDTH = 46
local MEDIA_WIDTH = 190

UI.GROUP_WIDTH, UI.GROUP_STEP, UI.CONTROL_WIDTH = GROUP_WIDTH, GROUP_WIDTH + GAP * 2, CONTROL_WIDTH

local make = {}

function make.toggle(parent, _, set)
    return UI.Toggle(parent, set), TOGGLE_WIDTH
end

function make.slider(parent, row, set)
    local control = UI.Slider(parent, row[4], row[5], row[6], set)
    control:SetWidth(CONTROL_WIDTH)
    return control, CONTROL_WIDTH
end

function make.dropdown(parent, row, set)
    local control = UI.Dropdown(parent, row[4], nil, set)
    control:SetWidth(CONTROL_WIDTH)
    return control, CONTROL_WIDTH
end

function make.text(parent, _, set)
    local well = UI.Well(parent)
    well:SetWidth(CONTROL_WIDTH)
    local box = well.box
    box:SetScript("OnEditFocusLost", function() set(strtrim(box:GetText())) end)
    function well:SetValue(value)
        if not box:HasFocus() then box:SetText(value or "") end
    end
    return well, CONTROL_WIDTH
end

function make.font(parent, _, set)
    local control = UI.Dropdown(parent, RT.Media.Fonts(), nil, set, RT.Media.Font)
    control:SetWidth(MEDIA_WIDTH)
    return control, MEDIA_WIDTH
end

function make.texture(parent, _, set)
    local control = UI.Dropdown(parent, RT.Media.Textures(), nil, set)
    control:SetWidth(MEDIA_WIDTH)
    return control, MEDIA_WIDTH
end

function make.backing(parent, _, set)
    local control = UI.Dropdown(parent, RT.Media.Backings(), nil, set)
    control:SetWidth(MEDIA_WIDTH)
    return control, MEDIA_WIDTH
end

function make.colour(parent, _, set)
    return UI.Swatch(parent, set), SWATCH_WIDTH
end

local function Choice(list)
    local values = {}
    for i = 1, #list do values[list[i]] = list[i] end
    return { values, list }
end

local rows = {}
UI.SettingRows = rows

function rows.toggle(row) return { key = row[2], label = row[3], toggle = true } end
function rows.slider(row) return { key = row[2], label = row[3], slider = { row[4], row[5], row[6] } } end
function rows.dropdown(row) return { key = row[2], label = row[3], choice = Choice(row[4]) } end
function rows.text(row) return { key = row[2], label = row[3], text = true } end
function rows.font(row) return { key = row[2], label = row[3], font = true } end
function rows.texture(row) return { key = row[2], label = row[3], texture = true } end
function rows.colour(row) return { key = row[2], label = row[3], colour = true } end
function rows.button(row) return { label = row[2], button = row[3], buttonText = row[4] } end

function rows.backing(row)
    return { key = row[2], label = row[3], choice = function()
        local choice = Choice(RT.Media.Backings())
        return choice[1], choice[2]
    end }
end

local function CardName(title)
    return title:sub(1, 1) .. title:sub(2):lower()
end

function UI.DeclareGroups(key, store, groups)
    local page = RT.Shared.Settings.Page(key, store)
    for i, group in ipairs(groups) do
        local card = { id = tostring(i), name = CardName(group.title), summary = group.note, order = i, open = true,
            store = group.store and RT.SettingsStore(group.store), rows = {} }
        for _, row in ipairs(group.rows) do
            if row[1] == "toggle" and row[2] == "enabled" and #card.rows == 0 then
                card.switch = "enabled"
            else
                local spec = rows[row[1]](row)
                spec.hidden = row.hidden
                card.rows[#card.rows + 1] = spec
            end
        end
        page:Card(card)
    end
    return page
end

function UI.BuildGroup(parent, group, Store, controls)
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Paint(panel, PANEL2, RULE)
    local heading = Label(panel, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", GROUP_PAD, -GROUP_PAD)
    heading:SetText(group.title)
    local y = GROUP_PAD + UI.BODY_SIZE + GAP
    if group.note then
        local note = Label(panel, UI.SMALL_SIZE + 1, MUTE)
        note:SetPoint("TOPLEFT", GROUP_PAD, -y)
        note:SetWidth(GROUP_WIDTH - GROUP_PAD * 2)
        note:SetText(group.note)
        y = y + note:GetStringHeight() + GAP
    end
    for i = 1, #group.rows do
        local row = group.rows[i]
        if row[1] == "button" then
            local button = Button(panel, row[2], false, row[3])
            button:SetPoint("TOPLEFT", GROUP_PAD, -(y + GAP))
        else
            local key = row[2]
            local control, width = make[row[1]](panel, row, function(value)
                Store()[key] = value
                if row.on then
                    local on = value ~= RT.Media.NONE
                    Store()[row.on] = on
                    for _, other in ipairs(controls) do
                        if other.key == row.on then other.control:SetValue(on) end
                    end
                end
                RT.Fire("SettingsChanged")
            end)
            control:SetPoint("RIGHT", panel, "TOPRIGHT", -GROUP_PAD, -(y + ROW_HEIGHT / 2))
            local label = Label(panel, UI.BODY_SIZE, INK)
            label:SetPoint("LEFT", panel, "TOPLEFT", GROUP_PAD, -(y + ROW_HEIGHT / 2))
            label:SetWidth(GROUP_WIDTH - GROUP_PAD * 2 - width - GAP * 2)
            label:SetJustifyV("MIDDLE")
            label:SetText(row[3])
            controls[#controls + 1] = { key = key, control = control }
        end
        y = y + ROW_HEIGHT
    end
    panel:SetSize(GROUP_WIDTH, y + GROUP_PAD)
    return panel
end
