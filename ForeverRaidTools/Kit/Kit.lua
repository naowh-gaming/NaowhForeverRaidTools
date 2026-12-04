-- Kit.lua: what Naowh Forever's settings kit (the other files in Kit, copied by sync-kit.py) needs from Naowh Forever: its theme, text and drawing helpers, and the switch, slider, dropdown and colour controls.
local _, ns = ...

local MEDIA = "Interface\\AddOns\\ForeverRaidTools\\Media\\"
local CHEVRON = MEDIA .. "Kit\\chevron.tga"
local COGS_ICON = MEDIA .. "Kit\\cog.tga"
local TRACK_TEX = MEDIA .. "Kit\\toggle_track.tga"
local KNOB_TEX = MEDIA .. "Kit\\toggle_knob.tga"
local CHECK_TEX = MEDIA .. "Kit\\check.tga"
local BLACK = { r = 0, g = 0, b = 0 }
local ROUND = 0.5
local CHEVRON_DOWN = -math.pi / 2
local PICK_TOLERANCE = 1 / 255
local MAX_FRAME_LEVEL = 9999
local BUTTON_TEXT_SIZE, BUTTON_TEXT_PAD = 12, 8
local DROPDOWN_W, DROPDOWN_H, DROPDOWN_TEXT_SIZE = 160, 24, 12
local DROPDOWN_TEXT_X, DROPDOWN_ARROW_ROOM, DROPDOWN_ARROW, DROPDOWN_ARROW_X = 8, 18, 10, 7
local SLIDER_TEXT_SIZE, SLIDER_BOX_INSET, SLIDER_MIN_FILL = 12, 4, 0.001
local SLIDER_PRECISION = "%.4f"
local SWATCH_W, SWATCH_H = 40, 20
local LINK_H, LINK_ARROW, LINK_ARROW_OUT, LINK_ARROW_ROOM, UNDERLINE_DROP = 18, 10, 2, 12, 1
local TOGGLE = { w = 40, h = 20, knobShare = 0.8, insetShare = 0.1, minInset = 2, markShare = 0.4, hit = 4 }
local COLOR_CODE = "|cff%02x%02x%02x%s|r"

ns.THEME = {
    bg     = { r = 0x19 / 255, g = 0x1b / 255, b = 0x1d / 255 },
    panel  = { r = 0x1e / 255, g = 0x20 / 255, b = 0x22 / 255 },
    line   = { r = 0x37 / 255, g = 0x3b / 255, b = 0x40 / 255 },
    fg     = { r = 0xf0 / 255, g = 0xf1 / 255, b = 0xf3 / 255 },
    muted  = { r = 0x9a / 255, g = 0x9e / 255, b = 0xa6 / 255 },
    grey   = { r = 0x3d / 255, g = 0x41 / 255, b = 0x46 / 255 },
    accent     = { r = 0x00 / 255, g = 0x91 / 255, b = 0xed / 255 },
    accentSoft = { r = 0x4d / 255, g = 0xb5 / 255, b = 0xf5 / 255 },
    accent2    = { r = 0x2f / 255, g = 0xe6 / 255, b = 0xb0 / 255 },
}
local T = ns.THEME
local WHITE_RGB = { r = 1, g = 1, b = 1 }

function ns.Gradient(tex, from, to, fromAlpha, toAlpha)
    tex:SetGradient("HORIZONTAL", CreateColor(from.r, from.g, from.b, fromAlpha or 1),
        CreateColor(to.r, to.g, to.b, toAlpha or 1))
end

local PI = 3.141592653589793
ns.Shared = {
    View = {}, Kinds = {}, Items = {}, Parts = {},
    Style = {
        TEXT_SIZE = 12, SMALL_SIZE = 11, GAP = 6, INDENT = 20, SECTION_H = 28, SECTION_TIGHT_H = 20,
        NOTE_PAD = 6, HOVER = 0.05, CARD_FILL = 0.025, CARD_PAD = 10, CARD_GAP = 10, CARD_BOTTOM = 6,
        CARD_MIN_W = 310, MAX_COLUMNS = 3, CARD_HEADER_H = 38, ICON = 30, ITEM_H = 40,
        SLIDER_H = 4, KNOB = 12, PANEL_PAD = 10, PANEL_HEADER = 30, BORDER_RGB = BLACK,
        ROUND = MEDIA .. "circle_mask", CROSS = MEDIA .. "Kit\\cross", OPEN_TURN = -PI / 2,
        ALPHA_RANGE = { 0, 100, 5 }, PERCENT_SCALE = 0.01,
    },
}
local Parts = ns.Shared.Parts

function ns.L(text, ...)
    if text ~= nil and select("#", ...) > 0 then return text:format(...) end
    return text
end

function ns.Upper(text)
    return text:upper()
end

function ns.Color(token, text)
    local c = T[token]
    return COLOR_CODE:format(c.r * 255, c.g * 255, c.b * 255, tostring(text))
end

function ns.UIFontPath()
    return ns.Media.Font(ns.Media.NAOWH)
end

ns.DataFontPath = ns.UIFontPath

function ns.Font(parent, size, flags, color)
    local c = color or T.fg
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.UIFontPath(), size, flags or "")
    fs:SetTextColor(c.r, c.g, c.b, 1)
    return fs
end

function ns.Solid(parent, layer, color, alpha)
    local c = color or T.panel
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetColorTexture(c.r, c.g, c.b, alpha or 1)
    return t
end

function ns.Hairline(tex, axis)
    if axis == "h" then tex:SetHeight(1) else tex:SetWidth(1) end
    return tex
end

function ns.Border(frame, color, alpha)
    local c = color or T.line
    local bf = CreateFrame("Frame", nil, frame)
    bf:SetAllPoints()
    bf:SetFrameLevel(math.min(frame:GetFrameLevel() + 1, MAX_FRAME_LEVEL))
    local edges = {}
    for i = 1, 4 do
        edges[i] = bf:CreateTexture(nil, "OVERLAY")
        edges[i]:SetColorTexture(c.r, c.g, c.b, alpha or 1)
    end
    edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT"); edges[1]:SetHeight(1)
    edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(1)
    edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT"); edges[3]:SetWidth(1)
    edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT"); edges[4]:SetWidth(1)
    local border = {}
    function border.SetColor(_, r, g, b, a)
        for i = 1, 4 do edges[i]:SetColorTexture(r, g, b, a or 1) end
    end
    return border
end

-- GetStringWidth reads 0 until the font has drawn, so measure again each frame until it has.
local function FitButton(btn)
    local need = btn.label:GetStringWidth()
    if need > btn:GetWidth() then btn:SetWidth(need + 2 * BUTTON_TEXT_PAD) end
    btn:SetScript("OnUpdate", need == 0 and (btn.label:GetText() or "") ~= "" and FitButton or nil)
end

function ns.Button(parent, text, w, h, onClick, plain)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(w, h)
    local fill = plain and T.grey or T.accent
    local bg = ns.Solid(btn, "BACKGROUND", fill, 1)
    bg:SetAllPoints()
    local border = ns.Border(btn, fill)
    local lbl = ns.Font(btn, BUTTON_TEXT_SIZE, nil, plain and T.fg or T.bg)
    lbl:SetPoint("CENTER")
    btn.label = lbl
    hooksecurefunc(lbl, "SetText", function() FitButton(btn) end)
    lbl:SetText(text)
    btn:SetScript("OnClick", function() if onClick then onClick() end end)
    btn:SetScript("OnEnter", function()
        if plain then
            border:SetColor(T.muted.r, T.muted.g, T.muted.b)
        else
            bg:SetColorTexture(T.accentSoft.r, T.accentSoft.g, T.accentSoft.b, 1)
        end
    end)
    btn:SetScript("OnLeave", function()
        border:SetColor(fill.r, fill.g, fill.b)
        bg:SetColorTexture(fill.r, fill.g, fill.b, 1)
    end)
    ns.Display.ButtonBorder(btn)
    return btn
end

function ns.SetButtonText(btn, text)
    btn.label:SetText(text)
end

function ns.NewEditBox(parent, opts)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetAutoFocus(false)
    box:SetTextInsets(opts.inset, opts.inset, 0, 0)
    ns.Solid(box, "BACKGROUND", opts.fill or T.bg, 1):SetAllPoints()
    ns.Border(box, opts.border)
    return box
end

local UI = {}
ns.UI = UI
UI.CHEVRON, UI.COGS_ICON, UI.CONTENT_PAD = CHEVRON, COGS_ICON, 20

function UI.ShowWidgetTooltip(owner, text)
    if type(text) == "function" then text = text() end
    if not text or text == "" then return end
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:SetText(text, T.fg.r, T.fg.g, T.fg.b, 1, true)
    GameTooltip:Show()
end

function UI.HideWidgetTooltip()
    GameTooltip:Hide()
end

local function TooltipEnter(frame)
    local title, body = frame._tipTitle, frame._tipBody
    if type(body) == "function" then body = body() end
    UI.ShowWidgetTooltip(frame, body and body ~= "" and ns.Color("accent", title) .. "\n" .. body or title)
end

function ns.Tooltip(frame, title, body)
    frame._tipTitle, frame._tipBody = title, body
    if frame._tipHooked then return end
    frame._tipHooked = true
    frame:HookScript("OnEnter", TooltipEnter)
    frame:HookScript("OnLeave", UI.HideWidgetTooltip)
end

local function LinkPaint(link, color)
    link.text:SetTextColor(color.r, color.g, color.b, 1)
    if link.arrow then link.arrow:SetVertexColor(color.r, color.g, color.b, 1) end
end

function Parts.Link(parent, onClick, arrow)
    local link = CreateFrame("Button", nil, parent)
    link:SetHeight(LINK_H)
    link.text = ns.Font(link, ns.Shared.Style.TEXT_SIZE, nil, T.accentSoft)
    if arrow then
        link.arrow = link:CreateTexture(nil, "ARTWORK")
        link.arrow:SetTexture(CHEVRON)
        link.arrow:SetSize(LINK_ARROW, LINK_ARROW)
        link.arrow:SetVertexColor(T.accentSoft.r, T.accentSoft.g, T.accentSoft.b, 1)
        link.arrow:SetPoint("RIGHT", LINK_ARROW_OUT, 0)
        link.text:SetPoint("RIGHT", link.arrow, "LEFT", 0, 0)
    else
        link.text:SetPoint("RIGHT")
    end
    link.underline = ns.Solid(link, "ARTWORK", T.fg, 1)
    link.underline:SetPoint("TOPLEFT", link.text, "BOTTOMLEFT", 0, -UNDERLINE_DROP)
    link.underline:SetPoint("TOPRIGHT", link.text, "BOTTOMRIGHT", 0, -UNDERLINE_DROP)
    link.underline:SetHeight(1)
    link.underline:Hide()
    link:SetScript("OnClick", onClick)
    link:SetScript("OnEnter", function()
        LinkPaint(link, T.fg)
        link.underline:Show()
    end)
    link:SetScript("OnLeave", function()
        LinkPaint(link, T.accentSoft)
        link.underline:Hide()
    end)
    return link
end

local function FitLink(link)
    local width = link.text:GetStringWidth()
    link:SetWidth(math.ceil(width) + (link.arrow and LINK_ARROW_ROOM or 0))
    link:SetScript("OnUpdate", width == 0 and (link.text:GetText() or "") ~= "" and FitLink or nil)
end

function Parts.SetLink(link, text)
    link.text:SetText(text)
    FitLink(link)
end

local function Smooth(tex)
    tex:SetTexelSnappingBias(0)
    tex:SetSnapToPixelGrid(false)
end

local function Truthy(v) return v and true or false end

function UI.BuildToggleControl(parent, frameLevel, get, set)
    local W, H = TOGGLE.w, TOGGLE.h
    local KNOB = math.floor(H * TOGGLE.knobShare + ROUND)
    local INSET = math.max(TOGGLE.minInset, math.floor(H * TOGGLE.insetShare + ROUND))
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(W, H)
    if frameLevel then t:SetFrameLevel(frameLevel) end
    t._get, t._set = get, set
    t:SetHitRectInsets(-TOGGLE.hit, -TOGGLE.hit, -TOGGLE.hit, -TOGGLE.hit)
    local track = t:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(TRACK_TEX)
    track:SetAllPoints()
    Smooth(track)
    local knob = t:CreateTexture(nil, "ARTWORK")
    knob:SetTexture(KNOB_TEX)
    knob:SetSize(KNOB, KNOB)
    Smooth(knob)
    local mark = t:CreateTexture(nil, "ARTWORK")
    mark:SetTexture(CHECK_TEX)
    mark:SetSize(H * TOGGLE.markShare, H * TOGGLE.markShare)
    mark:SetPoint("CENTER", t, "LEFT", H / 2, 0)
    Smooth(mark)
    local minus = ns.Solid(t, "ARTWORK", T.muted, 1)
    minus:SetSize(H * TOGGLE.markShare, 1)
    minus:SetPoint("CENTER", t, "RIGHT", -H / 2, 0)

    local on = false
    local function PaintTrack(from, to)
        ns.Gradient(track, from, to or from)
    end
    local function Paint(state)
        on = Truthy(state)
        mark:SetShown(on)
        minus:SetShown(not on)
        knob:ClearAllPoints()
        if on then
            PaintTrack(T.accent, T.accent2)
            knob:SetVertexColor(1, 1, 1, 1)
            knob:SetPoint("RIGHT", t, "RIGHT", -INSET, 0)
        else
            PaintTrack(T.line)
            knob:SetVertexColor(T.fg.r, T.fg.g, T.fg.b, 1)
            knob:SetPoint("LEFT", t, "LEFT", INSET, 0)
        end
    end
    t:SetScript("OnEnter", function()
        if on then PaintTrack(T.accentSoft, T.accent2) else PaintTrack(T.grey) end
    end)
    t:SetScript("OnLeave", function()
        if on then PaintTrack(T.accent, T.accent2) else PaintTrack(T.line) end
    end)
    local function Snap() Paint(Truthy(t._get())) end
    t:SetScript("OnClick", function()
        t._set(not Truthy(t._get()))
        Snap()
    end)
    Snap()
    t._refreshValue = Snap
    return t, Paint, Snap
end

local fontLists = setmetatable({}, { __mode = "k" })

local function MenuPicked(btn, _, index)
    btn._set(btn._order[index])
    btn._refreshLabel()
end

local function OpenDropdown(btn)
    local labels = wipe(btn.values)
    for i, key in ipairs(btn._order) do labels[i] = tostring(btn._values[key] or key) end
    btn.value = btn._values[btn._get()]
    btn.fontOf = fontLists[btn._values] and ns.Media.Font or nil
    UI.OpenMenu(btn)
end

function UI.BuildDropdownControl(parent, ddW, fLevel, values, order, get, set)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(ddW or DROPDOWN_W, DROPDOWN_H)
    if fLevel then btn:SetFrameLevel(fLevel) end
    ns.Solid(btn, "BACKGROUND", T.panel, 1):SetAllPoints()
    local border = ns.Border(btn, BLACK)
    local lbl = ns.Font(btn, DROPDOWN_TEXT_SIZE)
    lbl:SetPoint("LEFT", DROPDOWN_TEXT_X, 0)
    lbl:SetPoint("RIGHT", -DROPDOWN_ARROW_ROOM, 0)
    lbl:SetJustifyH("LEFT")
    lbl:SetWordWrap(false)
    local arrow = btn:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture(CHEVRON)
    arrow:SetSize(DROPDOWN_ARROW, DROPDOWN_ARROW)
    arrow:SetRotation(CHEVRON_DOWN)
    arrow:SetVertexColor(T.muted.r, T.muted.g, T.muted.b, 1)
    arrow:SetPoint("RIGHT", -DROPDOWN_ARROW_X, 0)
    btn._values, btn._order, btn._get, btn._set = values, order, get, set
    btn.values = {}
    btn.onChange = function(value, index) MenuPicked(btn, value, index) end
    btn._refreshLabel = function()
        local v = btn._get()
        lbl:SetText(btn._values[v] or tostring(v or ""))
    end
    btn.Pick = btn._refreshLabel
    btn._refreshValue = btn._refreshLabel
    btn:SetScript("OnMouseDown", OpenDropdown)
    btn:SetScript("OnEnter", function() border:SetColor(T.accent.r, T.accent.g, T.accent.b, 1) end)
    btn:SetScript("OnLeave", function() border:SetColor(BLACK.r, BLACK.g, BLACK.b, 1) end)
    btn:SetScript("OnHide", function() UI.CloseMenu(btn) end)
    btn._refreshLabel()
    return btn, lbl
end

local function SliderClamp(track, v)
    v = tonumber(v)
    if not v then return nil end
    local lo, hi, st = track._minV, track._maxV, track._step
    v = math.floor((v - lo) / st + ROUND) * st + lo
    v = tonumber((SLIDER_PRECISION):format(v))
    if v < lo then v = lo elseif v > hi then v = hi end
    return v
end

local function SliderValueBox(parent, inputW, inputH, inputFontSz, inputAlpha)
    local valBox = CreateFrame("EditBox", nil, parent)
    valBox:SetSize(inputW, inputH)
    valBox:SetAutoFocus(false)
    valBox:SetFont(ns.DataFontPath(), inputFontSz or SLIDER_TEXT_SIZE, "")
    valBox:SetTextColor(T.fg.r, T.fg.g, T.fg.b, 1)
    valBox:SetTextInsets(SLIDER_BOX_INSET, SLIDER_BOX_INSET, 0, 0)
    valBox:SetJustifyH("CENTER")
    valBox:SetAlpha(inputAlpha or 1)
    ns.Solid(valBox, "BACKGROUND", T.bg, 1):SetAllPoints()
    local boxBorder = ns.Border(valBox, BLACK)
    valBox:SetScript("OnEnter", function() boxBorder:SetColor(T.accent.r, T.accent.g, T.accent.b, 1) end)
    valBox:SetScript("OnLeave", function() boxBorder:SetColor(BLACK.r, BLACK.g, BLACK.b, 1) end)
    return valBox
end

function UI.BuildSliderCore(parent, trackW, trackH, thumbSz, inputW, inputH, inputFontSz,
                            inputAlpha, minV, maxV, step, get, set)
    local track = CreateFrame("Frame", nil, parent)
    track._minV, track._maxV, track._step = minV, maxV, step or 1
    local function Clamp(v) return SliderClamp(track, v) end

    track:SetSize(trackW, math.max(trackH, thumbSz))
    track:EnableMouse(true)
    track._get, track._set = get, set
    local rail = ns.Solid(track, "BACKGROUND", T.line, 1)
    rail:SetPoint("LEFT", 0, 0)
    rail:SetPoint("RIGHT", 0, 0)
    rail:SetHeight(trackH)
    local fill = ns.Solid(track, "BORDER", WHITE_RGB, 1)
    ns.Gradient(fill, T.accent, T.accent2)
    fill:SetPoint("LEFT", 0, 0)
    fill:SetHeight(trackH)
    local thumb = track:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture(KNOB_TEX)
    thumb:SetVertexColor(T.fg.r, T.fg.g, T.fg.b, 1)
    thumb:SetSize(thumbSz, thumbSz)
    local valBox = SliderValueBox(parent, inputW, inputH, inputFontSz, inputAlpha)

    local function Paint()
        local lo, hi = track._minV, track._maxV
        local v = Clamp(track._get()) or lo
        local frac = (hi > lo) and (v - lo) / (hi - lo) or 0
        fill:SetWidth(math.max(SLIDER_MIN_FILL, frac * trackW))
        thumb:ClearAllPoints()
        thumb:SetPoint("CENTER", track, "LEFT", frac * trackW, 0)
        valBox:SetText(track._format and track._format(v) or tostring(v))
        valBox:SetCursorPosition(0)
    end

    local function FromCursor()
        local scale = track:GetEffectiveScale()
        local cx = GetCursorPosition() / scale
        local left = track:GetLeft()
        if not left then return end
        local frac = (cx - left) / trackW
        if frac < 0 then frac = 0 elseif frac > 1 then frac = 1 end
        local v = Clamp(track._minV + frac * (track._maxV - track._minV))
        if v ~= nil and v ~= track._get() then track._set(v) end
        Paint()
    end

    local function EndDrag()
        track:SetScript("OnUpdate", nil)
        if UI.sliderDrag == track then UI.sliderDrag = nil end
    end
    local function OnDragUpdate()
        if not IsMouseButtonDown("LeftButton") then
            EndDrag()
            Paint()
            return
        end
        FromCursor()
    end
    track:SetScript("OnMouseDown", function()
        UI.sliderDrag = track
        FromCursor()
        track:SetScript("OnUpdate", OnDragUpdate)
    end)
    track:SetScript("OnMouseUp", function()
        EndDrag()
        Paint()
    end)
    track:SetScript("OnHide", EndDrag)

    local function Commit()
        local v = Clamp((valBox:GetText():gsub("[^%d%.%-]", "")))
        if v ~= nil then track._set(v) end
        Paint()
        valBox:ClearFocus()
    end
    valBox:SetScript("OnEnterPressed", Commit)
    valBox:SetScript("OnEditFocusLost", Commit)
    valBox:SetScript("OnEscapePressed", function()
        Paint()
        valBox:ClearFocus()
    end)

    Paint()
    track._refreshValue = Paint
    track._valBox = valBox
    return track, valBox, Paint
end

function UI.SetSliderRange(track, minV, maxV, step)
    track._minV, track._maxV, track._step = minV, maxV, step or 1
end

local function Near(a, b) return math.abs(a - b) <= PICK_TOLERANCE end

local function OpenColorPicker(swatchBtn, PaintSwatch)
    local read, write, withAlpha = swatchBtn._get, swatchBtn._set, swatchBtn._hasAlpha
    local r, g, b, a = read()
    r, g, b, a = r or 1, g or 1, b or 1, a or 1
    local changed = false
    local function Apply()
        local nr, ng, nb = ColorPickerFrame:GetColorRGB()
        local na = withAlpha and ColorPickerFrame:GetColorAlpha() or 1
        if not changed and Near(nr, r) and Near(ng, g) and Near(nb, b) and Near(na, a) then return end
        changed = true
        write(nr, ng, nb, na)
        PaintSwatch()
    end
    ColorPickerFrame:SetupColorPickerAndShow({
        r = r, g = g, b = b,
        opacity = a,
        hasOpacity = withAlpha and true or false,
        swatchFunc = Apply,
        opacityFunc = Apply,
        cancelFunc = function()
            if not changed then return end
            write(r, g, b, a)
            PaintSwatch()
        end,
    })
end

function UI.BuildColorSwatchControl(parent, get, set, hasAlpha)
    local swatchBtn = CreateFrame("Button", nil, parent)
    swatchBtn:SetSize(SWATCH_W, SWATCH_H)
    ns.Border(swatchBtn, BLACK)
    local swatch = ns.Solid(swatchBtn, "BACKGROUND", T.fg, 1)
    swatch:SetAllPoints()
    swatchBtn._get, swatchBtn._set, swatchBtn._hasAlpha = get, set, hasAlpha
    local function PaintSwatch()
        local r, g, b = swatchBtn._get()
        swatch:SetColorTexture(r or 1, g or 1, b or 1, 1)
    end
    PaintSwatch()
    swatchBtn._refreshValue = PaintSwatch
    swatchBtn:SetScript("OnClick", function() OpenColorPicker(swatchBtn, PaintSwatch) end)
    return swatchBtn
end

local function NameChoices(names)
    local values, order = {}, {}
    for i, name in ipairs(names) do
        values[name] = name
        order[i] = name
    end
    return values, order
end

function UI.FontChoices()
    local values, order = NameChoices(ns.Media.Fonts())
    fontLists[values] = true
    return values, order
end

function UI.TextureChoices()
    return NameChoices(ns.Media.Textures())
end
