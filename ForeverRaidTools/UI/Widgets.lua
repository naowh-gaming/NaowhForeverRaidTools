-- Widgets.lua: the look shared by every screen: colours, sizes, and the button, field, switch, slider and colour controls.
local _, RT = ...

local UI = RT.UI

local FONT = RT.Media.Font(RT.Media.NAOWH)
local WHITE = "Interface\\Buttons\\WHITE8x8"
local BACKDROP = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 }

local T = RT.THEME
local STUDIO = { T.bg.r, T.bg.g, T.bg.b }
local PANEL = STUDIO
local PANEL2 = { T.panel.r, T.panel.g, T.panel.b }
local RAISED = { T.grey.r, T.grey.g, T.grey.b }
local RULE = { T.line.r, T.line.g, T.line.b }
local INK = { T.fg.r, T.fg.g, T.fg.b }
local MUTE = { T.muted.r, T.muted.g, T.muted.b }
local AIR = { T.accent.r, T.accent.g, T.accent.b }
local AIR_INK = STUDIO

local BUTTON_HEIGHT, BUTTON_PAD = 26, 22
local SCROLL_BAR = 24
local BODY_SIZE, SMALL_SIZE = 13, 11
local BOX_SIZE, BOX_INSET = 16, 3
local TRACK_HEIGHT, THUMB_WIDTH, THUMB_HEIGHT = 4, 8, 16
local VALUE_WIDTH = 40
local SWATCH_WIDTH = 46
local POPUP_WIDTH, POPUP_HEIGHT, POPUP_LEVEL = 600, 380, 40
local CONFIRM_WIDTH, CONFIRM_HEIGHT = 360, 120
local TEXT_CONFIRM, TEXT_CANCEL = "Confirm", "Cancel"
local MENU_ROW, MENU_ROWS, MENU_EDGE, MENU_INSET, MENU_GAP, MENU_MIN_WIDTH = 22, 10, 1, 8, 2, 150
local MENU_BAR, MENU_THUMB = 8, 28
local TEXT_MENU_ARROW = "v"

UI.STUDIO, UI.PANEL, UI.PANEL2, UI.RAISED, UI.RULE = STUDIO, PANEL, PANEL2, RAISED, RULE
UI.INK, UI.MUTE, UI.AIR, UI.AIR_INK = INK, MUTE, AIR, AIR_INK
UI.LIVE_MUTE = { 0.227, 0.247, 0.294 }
UI.BAD = { 1, 0.294, 0.294 }
UI.GOOD = { 0.184, 0.824, 0.478 }
UI.PAGE_WIDTH, UI.PAGE_HEIGHT = 1000, 604
UI.PAD, UI.GAP = 14, 6
UI.BUTTON_HEIGHT, UI.SCROLL_BAR = BUTTON_HEIGHT, SCROLL_BAR
UI.HEAD_SIZE, UI.TITLE_SIZE, UI.BODY_SIZE, UI.SMALL_SIZE = 22, 16, BODY_SIZE, SMALL_SIZE

local function Paint(f, bg, edge)
    f:SetBackdrop(BACKDROP)
    f:SetBackdropColor(bg[1], bg[2], bg[3])
    f:SetBackdropBorderColor(edge[1], edge[2], edge[3])
end
UI.Paint = Paint

local function Label(parent, size, colour)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size, "")
    fs:SetTextColor(colour[1], colour[2], colour[3])
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    return fs
end
UI.Label = Label

local function Button(parent, text, primary, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b.label = Label(b, SMALL_SIZE + 1, INK)
    b.label:SetPoint("CENTER")
    b:SetHeight(BUTTON_HEIGHT)
    function b:SetLabel(value)
        self.label:SetText(value:upper())
        if not self.fixed then self:SetWidth(self.label:GetStringWidth() + BUTTON_PAD) end
    end
    function b:SetPrimary(on)
        Paint(self, on and AIR or RAISED, on and AIR or RULE)
        if on and not self.shine then
            self.shine = self:CreateTexture(nil, "BORDER")
            self.shine:SetPoint("TOPLEFT", 1, -1)
            self.shine:SetPoint("BOTTOMRIGHT", -1, 1)
            self.shine:SetColorTexture(1, 1, 1, 1)
            RT.Gradient(self.shine, T.accent, T.accent2)
        end
        if self.shine then self.shine:SetShown(on) end
        local ink = on and AIR_INK or INK
        self.label:SetTextColor(ink[1], ink[2], ink[3])
        self.primary = on
    end
    b:SetPrimary(primary)
    b:SetLabel(text)
    b:SetScript("OnEnter", function(self)
        if not self.primary then self:SetBackdropBorderColor(MUTE[1], MUTE[2], MUTE[3]) end
    end)
    b:SetScript("OnLeave", function(self)
        if not self.primary then self:SetBackdropBorderColor(RULE[1], RULE[2], RULE[3]) end
    end)
    b:SetScript("OnClick", onClick)
    return b
end
UI.Button = Button

function UI.Well(parent, multiLine)
    local well = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Paint(well, STUDIO, RULE)
    well:SetHeight(BUTTON_HEIGHT)
    if multiLine then return well end
    local box = CreateFrame("EditBox", nil, well)
    box:SetFont(FONT, BODY_SIZE, "")
    box:SetTextColor(INK[1], INK[2], INK[3])
    box:SetAutoFocus(false)
    box:SetPoint("TOPLEFT", 8, 0)
    box:SetPoint("BOTTOMRIGHT", -8, 0)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    well.box = box
    return well
end

function UI.ScrollEdit(name, well)
    local scrollFrame = CreateFrame("ScrollFrame", name, well, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 8, -8)
    scrollFrame:SetPoint("BOTTOMRIGHT", -SCROLL_BAR - 4, 8)
    local box = CreateFrame("EditBox", nil, scrollFrame)
    box:SetFont(FONT, BODY_SIZE, "")
    box:SetTextColor(INK[1], INK[2], INK[3])
    box:SetAutoFocus(false)
    box:SetMultiLine(true)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    scrollFrame:SetScrollChild(box)
    well:EnableMouse(true)
    well:SetScript("OnMouseDown", function() box:SetFocus() end)
    return box, scrollFrame
end

local menu

local function FillMenu()
    local owner = menu.owner
    local values = owner.values
    local shown, hidden = math.min(#values, MENU_ROWS), math.max(0, #values - MENU_ROWS)
    menu.offset = math.max(0, math.min(menu.offset, hidden))
    for i = 1, MENU_ROWS do
        local row, value = menu.rows[i], values[menu.offset + i]
        row:SetShown(value ~= nil)
        if value then
            local ink = value == owner.value and AIR or INK
            row.value, row.index = value, menu.offset + i
            row:SetPoint("RIGHT", -MENU_EDGE - (hidden > 0 and MENU_BAR + MENU_GAP or 0), 0)
            row.label:SetFont(owner.fontOf and owner.fontOf(value) or FONT, BODY_SIZE, "")
            row.label:SetText(value == "" and owner.defaultLabel or value)
            row.label:SetTextColor(ink[1], ink[2], ink[3])
        end
    end
    menu.bar:SetShown(hidden > 0)
    if hidden > 0 then
        menu.filling = true
        menu.bar:SetMinMaxValues(0, hidden)
        menu.bar:SetValue(menu.offset)
        menu.filling = false
    end
    menu:SetHeight(MENU_EDGE * 2 + shown * MENU_ROW)
end

local function BuildMenu()
    menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    menu:SetFrameStrata("TOOLTIP")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    Paint(menu, STUDIO, AIR)
    menu.away = CreateFrame("Button", nil, UIParent)
    menu.away:SetAllPoints()
    menu.away:SetFrameStrata("FULLSCREEN_DIALOG")
    menu.away:SetScript("OnClick", function() menu:Hide() end)
    menu.rows = {}
    for i = 1, MENU_ROWS do
        local row = CreateFrame("Button", nil, menu)
        row:SetPoint("TOPLEFT", MENU_EDGE, -MENU_EDGE - (i - 1) * MENU_ROW)
        row:SetHeight(MENU_ROW)
        row.back = row:CreateTexture(nil, "BACKGROUND")
        row.back:SetAllPoints()
        row.back:SetColorTexture(RAISED[1], RAISED[2], RAISED[3])
        row.back:Hide()
        row.label = Label(row, BODY_SIZE, INK)
        row.label:SetPoint("LEFT", MENU_INSET, 0)
        row.label:SetPoint("RIGHT", -MENU_INSET, 0)
        row.label:SetJustifyV("MIDDLE")
        row.label:SetWordWrap(false)
        row:SetScript("OnEnter", function(self) self.back:Show() end)
        row:SetScript("OnLeave", function(self) self.back:Hide() end)
        row:SetScript("OnClick", function(self)
            local owner = menu.owner
            menu:Hide()
            owner:Pick(self.value)
            owner.onChange(self.value, self.index)
        end)
        menu.rows[i] = row
    end
    local bar = CreateFrame("Slider", nil, menu)
    bar:SetOrientation("VERTICAL")
    bar:SetPoint("TOPRIGHT", -MENU_EDGE, -MENU_EDGE)
    bar:SetPoint("BOTTOMRIGHT", -MENU_EDGE, MENU_EDGE)
    bar:SetWidth(MENU_BAR)
    bar:SetValueStep(1)
    bar:SetObeyStepOnDrag(true)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(RULE[1], RULE[2], RULE[3])
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(MENU_BAR, MENU_THUMB)
    thumb:SetColorTexture(MUTE[1], MUTE[2], MUTE[3])
    bar:SetThumbTexture(thumb)
    bar:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value + 0.5)
        if menu.filling or value == menu.offset then return end
        menu.offset = value
        FillMenu()
    end)
    menu.bar = bar
    menu:EnableMouseWheel(true)
    menu:SetScript("OnMouseWheel", function(_, delta)
        menu.offset = menu.offset - delta
        FillMenu()
    end)
    menu:SetScript("OnHide", function()
        menu.owner = nil
        menu.away:Hide()
    end)
end

local function OpenMenu(owner)
    if not menu then BuildMenu() end
    if menu.owner == owner then return menu:Hide() end
    menu:Hide()
    menu.owner, menu.offset = owner, 0
    for i = 1, #owner.values do
        if owner.values[i] == owner.value then menu.offset = i - 1 end
    end
    menu:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -MENU_GAP)
    menu:SetWidth(math.max(owner:GetWidth(), MENU_MIN_WIDTH))
    FillMenu()
    menu.away:Show()
    menu:Show()
end

UI.OpenMenu = OpenMenu

function UI.CloseMenu(owner)
    if menu and menu.owner == owner then menu:Hide() end
end

function UI.Dropdown(parent, values, defaultLabel, onChange, fontOf)
    local b
    b = Button(parent, defaultLabel or values[1] or "", false, function() OpenMenu(b) end)
    b.fixed = true
    b.values, b.defaultLabel, b.onChange, b.fontOf = values, defaultLabel, onChange, fontOf
    b.arrow = Label(b, SMALL_SIZE, MUTE)
    b.arrow:SetPoint("RIGHT", -MENU_INSET, 0)
    b.arrow:SetText(TEXT_MENU_ARROW)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", MENU_INSET, 0)
    b.label:SetPoint("RIGHT", b.arrow, "LEFT", -MENU_GAP, 0)
    b.label:SetJustifyV("MIDDLE")
    b.label:SetWordWrap(false)
    function b:SetValue(value)
        local match = values[1] or ""
        for i = 1, #values do
            if values[i]:lower() == tostring(value):lower() then match = values[i] end
        end
        self.value = match
        self:SetLabel(match == "" and defaultLabel or match)
    end
    b.Pick = b.SetValue
    b:SetScript("OnHide", function(self)
        if menu and menu.owner == self then menu:Hide() end
    end)
    b:SetValue(values[1])
    return b
end

function UI.Toggle(parent, onChange)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(BOX_SIZE, BOX_SIZE)
    Paint(b, STUDIO, RULE)
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetPoint("TOPLEFT", BOX_INSET, -BOX_INSET)
    b.mark:SetPoint("BOTTOMRIGHT", -BOX_INSET, BOX_INSET)
    b.mark:SetColorTexture(AIR[1], AIR[2], AIR[3])
    function b:SetValue(on)
        self.value = on and true or false
        self.mark:SetShown(self.value)
    end
    b:SetScript("OnClick", function(self)
        self:SetValue(not self.value)
        onChange(self.value)
    end)
    return b
end

function UI.Slider(parent, low, high, step, onChange)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(THUMB_HEIGHT)
    local slider = CreateFrame("Slider", nil, holder)
    slider:SetPoint("LEFT")
    slider:SetPoint("RIGHT", -VALUE_WIDTH, 0)
    slider:SetHeight(THUMB_HEIGHT)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(low, high)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(TRACK_HEIGHT)
    track:SetColorTexture(RAISED[1], RAISED[2], RAISED[3])
    local thumb = slider:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(THUMB_WIDTH, THUMB_HEIGHT)
    thumb:SetColorTexture(AIR[1], AIR[2], AIR[3])
    slider:SetThumbTexture(thumb)
    local value = CreateFrame("EditBox", nil, holder)
    value:SetFont(FONT, BODY_SIZE, "")
    value:SetTextColor(INK[1], INK[2], INK[3])
    value:SetAutoFocus(false)
    value:SetJustifyH("RIGHT")
    value:SetPoint("RIGHT")
    value:SetSize(VALUE_WIDTH - 4, THUMB_HEIGHT)
    local function Show(v)
        value:SetText(step < 1 and ("%.1f"):format(v) or ("%d"):format(v))
    end
    value:SetScript("OnEnterPressed", function(self)
        local typed = tonumber(self:GetText())
        if typed then
            typed = low + math.floor((typed - low) / step + 0.5) * step
            slider:SetValue(math.max(low, math.min(high, typed)))
        end
        self:ClearFocus()
    end)
    value:SetScript("OnEscapePressed", value.ClearFocus)
    value:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    value:SetScript("OnEditFocusLost", function(self)
        self:HighlightText(0, 0)
        Show(slider:GetValue())
    end)
    function holder:SetValue(v)
        self.setting = true
        slider:SetValue(v)
        self.setting = false
        Show(v)
    end
    slider:SetScript("OnValueChanged", function(_, v)
        Show(v)
        if not holder.setting then onChange(v) end
    end)
    return holder
end

function UI.Swatch(parent, onChange)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(SWATCH_WIDTH, BUTTON_HEIGHT - 4)
    function b:SetValue(colour)
        self.value = colour
        Paint(self, { colour.r, colour.g, colour.b }, RULE)
    end
    b:SetScript("OnClick", function(self)
        local old = self.value
        local function Apply(colour)
            self:SetValue(colour)
            onChange(colour)
        end
        ColorPickerFrame:SetupColorPickerAndShow({
            r = old.r, g = old.g, b = old.b,
            swatchFunc = function()
                local r, g, blue = ColorPickerFrame:GetColorRGB()
                Apply({ r = r, g = g, b = blue })
            end,
            cancelFunc = function() Apply(old) end,
        })
    end)
    return b
end

function UI.Clock(seconds)
    local s = math.abs(seconds)
    local text = ("%d:%02d"):format(math.floor(s / 60), math.floor(s % 60))
    if s % 1 > 0 then text = text .. ("%.1f"):format(s % 1):sub(2) end
    return text
end

function UI.RaidColours()
    local map = {}
    for i = 1, GetNumGroupMembers() do
        local name, _, _, _, _, classFile = GetRaidRosterInfo(i)
        local colour = name and classFile and RAID_CLASS_COLORS[classFile]
        if colour then map[name:match("^[^%s%-]+"):lower()] = colour end
    end
    return map
end

local confirm

function UI.Confirm(text, onConfirm)
    if not confirm then
        confirm = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        confirm:SetSize(CONFIRM_WIDTH, CONFIRM_HEIGHT)
        confirm:SetPoint("CENTER")
        confirm:SetFrameStrata("FULLSCREEN_DIALOG")
        confirm:EnableMouse(true)
        Paint(confirm, PANEL2, AIR)
        confirm.text = Label(confirm, BODY_SIZE + 1, INK)
        confirm.text:SetPoint("TOPLEFT", UI.PAD, -UI.PAD * 1.5)
        confirm.text:SetPoint("TOPRIGHT", -UI.PAD, -UI.PAD * 1.5)
        confirm.text:SetJustifyH("CENTER")
        local yes = Button(confirm, TEXT_CONFIRM, true, function()
            confirm:Hide()
            confirm.onConfirm()
        end)
        yes:SetPoint("BOTTOMRIGHT", confirm, "BOTTOM", -UI.GAP / 2, UI.PAD)
        local no = Button(confirm, TEXT_CANCEL, false, function() confirm:Hide() end)
        no:SetPoint("BOTTOMLEFT", confirm, "BOTTOM", UI.GAP / 2, UI.PAD)
    end
    confirm.text:SetText(text)
    confirm.onConfirm = onConfirm
    confirm:Show()
end

function UI.TextPopup(parent, scrollName)
    local popup = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    popup:SetSize(POPUP_WIDTH, POPUP_HEIGHT)
    popup:SetPoint("CENTER")
    popup:SetFrameLevel(parent:GetFrameLevel() + POPUP_LEVEL)
    popup:EnableMouse(true)
    Paint(popup, PANEL, AIR)
    local title = Label(popup, UI.TITLE_SIZE, INK)
    title:SetPoint("TOPLEFT", UI.PAD, -UI.PAD)
    local help = Label(popup, SMALL_SIZE + 1, MUTE)
    help:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -UI.GAP)
    help:SetWidth(POPUP_WIDTH - UI.PAD * 2)
    local well = UI.Well(popup, true)
    well:SetPoint("TOPLEFT", UI.PAD, -(UI.PAD + UI.TITLE_SIZE + BODY_SIZE * 2 + UI.GAP * 4))
    well:SetPoint("BOTTOMRIGHT", -UI.PAD, UI.PAD + BUTTON_HEIGHT + UI.GAP * 2)
    local box = UI.ScrollEdit(scrollName, well)
    box:SetWidth(POPUP_WIDTH - UI.PAD * 2 - SCROLL_BAR - 20)
    local go = Button(popup, "", true, function()
        popup:Hide()
        if popup.onDone then popup.onDone(box:GetText()) end
    end)
    go:SetPoint("BOTTOMLEFT", UI.PAD, UI.PAD)
    local cancel = Button(popup, "Cancel", false, function() popup:Hide() end)
    cancel:SetPoint("LEFT", go, "RIGHT", UI.GAP, 0)
    popup.footer = cancel
    function popup:Open(spec)
        title:SetText(spec.title)
        help:SetText(spec.help)
        go:SetLabel(spec.button)
        cancel:SetShown(spec.onDone ~= nil)
        self.onDone = spec.onDone
        box:SetText(spec.text or "")
        self:Show()
        box:SetFocus()
        if spec.text then box:HighlightText() end
    end
    popup:Hide()
    return popup
end
