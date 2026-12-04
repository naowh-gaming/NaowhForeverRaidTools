-- Display.lua: the in-combat reminder displays (text, bars, icons, circles), their speech and sounds, raid frame glows, and the unlock mode that moves them.
local _, RT = ...

local Display = {}
RT.Display = Display

local GetTime = GetTime
local ceil = math.ceil

local Media = RT.Media

local MARKER = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:0|t"
local MARKERS = { star = 1, circle = 2, diamond = 3, triangle = 4, moon = 5, square = 6, cross = 7, skull = 8 }

local AIR = { 1, 0.784, 0.239 }
local AIR_INK = { 0.141, 0.102, 0 }
local INK = { 0.961, 0.965, 0.973 }
local STUDIO = { 0.031, 0.035, 0.047 }

local TEXT_WIDTH = 400
local BAR_EDGE = 6
local BAR_INSET = 10
local ICON_CROP = 0.08
local EDGE = 1
local PIXELS_EDGE, PIXELS_LEVEL = 16, 10
local FRAME_BORDER = "Pixels Textured"
local BUTTON_EDGE, BUTTON_HOVER = 12, 0.08
local NAME_GAP = 3
local DECIMALS_UNDER = 3
local GO_UNDER = 0.5
local ANCHOR_WIDTH, ANCHOR_HEIGHT = 150, 22
local EDIT_WIDTH, EDIT_GAP = 44, 2
local RING_BACK_ALPHA = 0.6
local BACKING_PAD, BACKING_ALPHA = 6, 0.8
local HANDLE_FONT = 13
local PREVIEW_LOOP = 8
local TICK_WIDTH, TICK_ALPHA = 2, 0.8
local GLOW_SIZE, GLOW_LEVEL = 2, 10
local GLOW_COLOUR = { r = 0.078, g = 0.961, b = 0.341 }
local SOUND_CHANNEL = "Master"

local KINDS = { "Text", "Bar", "Icon", "Circle" }
local ANCHORS = { "Text", "Bar", "Icon", "Circle", "Notice", "Interrupt", "Break", "BossBar", "BossEmph", "Note", "Markers", "Buffs" }
local STYLE_KEY = { Text = "text", Bar = "bar", Icon = "icon", Circle = "circle" }
local ANCHOR_LABEL = { Text = "Text reminders", Bar = "Bar reminders", Icon = "Icon reminders", Circle = "Circle reminders", Notice = "Ready check text", Interrupt = "Interrupts", Break = "Break timer", BossBar = "Boss bars", BossEmph = "Emphasized boss bars", Note = "Raid note on screen", Markers = "Marker bar", Buffs = "Buffs and consumables" }
local TEXT_EDIT = "Edit"
-- Size and Move shows the groups switched on; the rest stay hidden until picked on the move bar.
local GROUPS = {
    { key = "bosses", label = "Boss bars", kinds = { "BossBar", "BossEmph" }, on = true },
    { key = "leader", label = "Raid leader", kinds = { "Notice", "Break", "Markers" }, on = true },
    { key = "buffs", label = "Buffs", kinds = { "Buffs" }, on = true },
    { key = "reminders", label = "Reminders", kinds = { "Text", "Bar", "Icon", "Circle", "Note" } },
    { key = "interrupts", label = "Interrupts", kinds = { "Interrupt" } },
    { key = "tracked", label = "Tracked auras", kinds = { "Tracked" } },
}
local GROUP_OF = {}
for _, group in ipairs(GROUPS) do
    for _, kind in ipairs(group.kinds) do GROUP_OF[kind] = group end
end
local NOTICE_SAMPLE = "Missing: Neck\nDurability 18%\nYou are in group 2"
local PREVIEW = {
    { text = "Personals", display = "Text" },
    { text = "Stack on {cross}", display = "Text", offset = 1.5 },
    { text = "Breath", display = "Bar" },
    { text = "Dodge", display = "Bar", offset = 2 },
    { text = "Shield Wall", display = "Icon", spellID = 871 },
    { text = "Barkskin", display = "Icon", spellID = 22812, offset = 2 },
    { text = "Soak", display = "Circle" },
}

local root
local anchors, pools, active = {}, {}, {}
local glows = {}
local unlocked = false
local previewTimer
local notice, noticeBack, noticeTimer

local function Plain(text)
    return (text:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("{.-}", ""))
end

local function Marked(text)
    return (text:gsub("{(%w+)}", function(name)
        local index = MARKERS[name] or tonumber(name:match("^rt([1-8])$"))
        if index then return MARKER:format(index) end
    end))
end

Display.Marked = Marked

local function Speak(text)
    local S = RT.Settings()
    if not S.ttsEnabled or text == "" then return end
    local voices = C_VoiceChat.GetTtsVoices()
    local voice = S.ttsVoice or (voices and voices[1] and voices[1].voiceID)
    if not voice then return end
    C_VoiceChat.SpeakText(voice, text, S.ttsRate, S.ttsVolume, true)
end

Display.Speak = Speak

-- NaowhUI_Media ships the numbers 1 to 10 spoken, with separate Korean and Chinese recordings.
local NAOWH_NUMBER = "Interface\\AddOns\\NaowhUI_Media\\Shared\\Sounds\\%d%s.ogg"
local ASIAN = { koKR = true, zhCN = true, zhTW = true }

function Display.Count(n)
    if RT.Settings().countVoice == "Naowh" and n <= 10 and C_AddOns.IsAddOnLoaded("NaowhUI_Media") then
        PlaySoundFile(NAOWH_NUMBER:format(n, ASIAN[GetLocale()] and "Asia" or ""), SOUND_CHANNEL)
    else
        Speak(tostring(n))
    end
end

local function Remaining(seconds, hide)
    if hide then return "" end
    if seconds <= 0 then return "0" end
    if seconds < DECIMALS_UNDER then return ("%.1f"):format(seconds) end
    return tostring(ceil(seconds))
end

local function SoundID(sound)
    return sound and (tonumber(sound) or RT.AuraSounds.SoundID(sound))
end

local function PlaySound(sound)
    local id = SoundID(sound)
    if id then PlaySoundFile(id, SOUND_CHANNEL) end
end

Display.PlaySound = PlaySound

local function Label(parent, size, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(Media.Font(), size, flags or "OUTLINE")
    fs:SetTextColor(INK[1], INK[2], INK[3])
    return fs
end

local function Border(frame, around, size)
    local edge = size or PIXELS_EDGE
    local solid = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    solid:SetPoint("TOPLEFT", around or frame, "TOPLEFT", -EDGE, EDGE)
    solid:SetPoint("BOTTOMRIGHT", around or frame, "BOTTOMRIGHT", EDGE, -EDGE)
    solid:SetColorTexture(0, 0, 0)
    local art = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    art:SetPoint("TOPLEFT", around or frame, "TOPLEFT", -edge / 2, edge / 2)
    art:SetPoint("BOTTOMRIGHT", around or frame, "BOTTOMRIGHT", edge / 2, -edge / 2)
    art:Hide()
    local border = {}
    function border:SetStyle(name)
        art:SetFrameLevel(frame:GetFrameLevel() + PIXELS_LEVEL)
        if name == self.name then return end
        self.name = name
        local path, tint = Media.Border(name)
        self.textured = path ~= nil
        if path then
            art:SetBackdrop({ edgeFile = path, edgeSize = edge })
            art:SetBackdropBorderColor(tint, tint, tint)
        end
    end
    function border:SetShown(shown)
        shown = shown and self.name ~= Media.NONE
        solid:SetShown(shown and not self.textured)
        art:SetShown(shown and self.textured)
    end
    return border
end

Display.Border = Border

function Display.FrameBorder(frame, inset, size)
    local around
    if inset then
        around = frame:CreateTexture()
        around:SetPoint("TOPLEFT", inset, -inset)
        around:SetPoint("BOTTOMRIGHT", -inset, inset)
    end
    local border = Border(frame, around, size)
    border:SetStyle(FRAME_BORDER)
    border:SetShown(true)
    return border
end

-- Buttons wear the frames' border a size thinner, and a faint white wash that the HIGHLIGHT layer shows on hover.
function Display.ButtonBorder(button)
    local border = Display.FrameBorder(button, nil, BUTTON_EDGE)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, BUTTON_HOVER)
    return border
end

local function Backing(parent, text)
    local back = parent:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", text, "TOPLEFT", -BACKING_PAD, BACKING_PAD)
    back:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", BACKING_PAD, -BACKING_PAD)
    back.border = Border(parent, back)
    return back
end

local function ShowBacking(back, shown)
    back:SetShown(shown and back.on)
    back.border:SetShown(shown and back.bordered)
end

local function StyleBacking(back, style)
    local c = style.backColour
    back.on = style.back ~= Media.NONE
    back.bordered = style.border
    back.border:SetStyle(style.borderStyle)
    back:SetTexture(Media.Texture(style.back))
    back:SetVertexColor(c.r, c.g, c.b, BACKING_ALPHA)
end

Display.Backing, Display.ShowBacking, Display.StyleBacking = Backing, ShowBacking, StyleBacking

local build = {}

function build.Text(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.label = Label(f, 12, "THICKOUTLINE")
    f.label:SetPoint("CENTER")
    f.back = Backing(f, f.label)
    function f:Style(style)
        StyleBacking(self.back, style)
        ShowBacking(self.back, true)
        self:SetSize(TEXT_WIDTH, style.size)
        self.label:SetFont(Media.Font(style.font), style.size, Media.Flags("THICKOUTLINE", style.slug))
        self.stepY = style.size + style.spacing
    end
    function f:Paint(item, left, style)
        self.label:SetText(item.text .. " " .. Remaining(left, item.hideTimer))
        local c = item.ink or item.colour or style.colour
        self.label:SetTextColor(c.r, c.g, c.b, c.a or 1)
    end
    return f
end

function build.Bar(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.back = f:CreateTexture(nil, "BACKGROUND")
    f.back:SetAllPoints()
    f.border = Border(f)
    f.fill = CreateFrame("StatusBar", nil, f)
    f.fill:SetPoint("TOPLEFT", BAR_EDGE, 0)
    f.fill:SetPoint("BOTTOMRIGHT")
    f.edge = f:CreateTexture(nil, "ARTWORK")
    f.edge:SetPoint("TOPLEFT")
    f.edge:SetPoint("BOTTOMLEFT")
    f.edge:SetWidth(BAR_EDGE)
    f.edge:SetColorTexture(AIR[1], AIR[2], AIR[3])
    f.name = Label(f.fill, 12, "")
    f.name:SetPoint("LEFT", BAR_INSET, 0)
    f.time = Label(f.fill, 12, "")
    f.time:SetPoint("RIGHT", -BAR_INSET, 0)
    f.ticks = {}
    function f:Style(style)
        self.fillWidth = style.width - BAR_EDGE
        self:SetSize(style.width, style.height)
        self.border:SetStyle(style.borderStyle)
        self.border:SetShown(style.border)
        local font = Media.Font(style.font)
        self.fill:SetStatusBarTexture(Media.Texture(style.texture))
        self.name:SetFont(font, style.size, Media.Flags("", style.slug))
        self.time:SetFont(font, style.size, Media.Flags("", style.slug))
        self.stepY = style.height + style.spacing
    end
    function f:Start(item)
        local ticks = item.ticks or {}
        for i = 1, math.max(#ticks, #self.ticks) do
            local tick = self.ticks[i]
            if not tick and ticks[i] then
                tick = self.fill:CreateTexture(nil, "OVERLAY")
                tick:SetColorTexture(1, 1, 1, TICK_ALPHA)
                tick:SetWidth(TICK_WIDTH)
                self.ticks[i] = tick
            end
            local at = ticks[i]
            tick:SetShown(at ~= nil and at < item.duration)
            if at then
                tick:ClearAllPoints()
                tick:SetPoint("TOP", self.fill, "TOPLEFT", self.fillWidth * at / item.duration, 0)
                tick:SetPoint("BOTTOM", self.fill, "BOTTOMLEFT", self.fillWidth * at / item.duration, 0)
            end
        end
    end
    function f:Paint(item, left, style)
        local go = left <= GO_UNDER
        local c = item.colour or style.fill
        local ink = item.ink or style.ink
        self.back:SetColorTexture(STUDIO[1], STUDIO[2], STUDIO[3], go and 0 or 0.9)
        if go then
            self.fill:SetStatusBarColor(AIR[1], AIR[2], AIR[3])
            self.fill:SetMinMaxValues(0, 1)
            self.fill:SetValue(1)
            self.name:SetTextColor(AIR_INK[1], AIR_INK[2], AIR_INK[3])
            self.time:SetTextColor(AIR_INK[1], AIR_INK[2], AIR_INK[3])
        else
            self.fill:SetStatusBarColor(c.r, c.g, c.b, c.a or 1)
            self.fill:SetMinMaxValues(0, item.duration)
            self.fill:SetValue(left)
            self.name:SetTextColor(ink.r, ink.g, ink.b)
            self.time:SetTextColor(ink.r, ink.g, ink.b)
        end
        self.name:SetText(item.text)
        self.time:SetText(Remaining(left, item.hideTimer))
    end
    return f
end

function build.Icon(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.border = Border(f)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    f.swipe = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.swipe:SetAllPoints()
    f.swipe:SetHideCountdownNumbers(true)
    f.swipe:Show()
    f.time = Label(f.swipe, 12)
    f.name = Label(f, 12)
    f.name:SetPoint("TOP", f, "BOTTOM", 0, -NAME_GAP)
    function f:Style(style)
        self:SetSize(style.width, style.height)
        self.border:SetStyle(style.borderStyle)
        self.border:SetShown(style.border)
        local font, ink = Media.Font(style.font), style.ink
        self.name:SetFont(font, style.size, Media.Flags("OUTLINE", style.slug))
        self.time:SetFont(font, style.timerSize, Media.Flags("OUTLINE", style.slug))
        self.name:SetTextColor(ink.r, ink.g, ink.b)
        self.time:SetTextColor(ink.r, ink.g, ink.b)
        self.time:SetShown(style.showTimer)
        local point = Media.Point(style.timerAt)
        self.time:ClearAllPoints()
        self.time:SetPoint(point, self, point, style.timerX, style.timerY)
        self.showSwipe = style.showSwipe
        self.stepX = style.width + style.spacing
        self.stepY = style.height + style.spacing + style.size + NAME_GAP
    end
    function f:Start(item)
        self.icon:SetTexture(item.icon or QUESTION_MARK_ICON)
        self.swipe:SetDrawSwipe(self.showSwipe and not item.hideSwipe)
        self.swipe:SetCooldown(item.expires - item.duration, item.duration)
        self.name:SetText(item.text)
        if item.ink then self.name:SetTextColor(item.ink.r, item.ink.g, item.ink.b) end
    end
    function f:Paint(item, left)
        self.time:SetText(Remaining(left, item.hideTimer))
    end
    return f
end

function build.Circle(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.back = f:CreateTexture(nil, "BACKGROUND")
    f.back:SetAllPoints()
    f.swipe = CreateFrame("Cooldown", nil, f)
    f.swipe:SetAllPoints()
    f.swipe:SetHideCountdownNumbers(true)
    f.swipe:SetDrawEdge(false)
    f.swipe:SetDrawBling(false)
    f.time = Label(f.swipe, 12)
    f.time:SetPoint("CENTER")
    f.name = Label(f, 12)
    f.name:SetPoint("TOP", f, "BOTTOM", 0, -NAME_GAP)
    function f:Style(style)
        local font, ink, shape = Media.Font(style.font), style.ink, Media.Shape(style.shape)
        self:SetSize(style.size, style.size)
        self.back:SetTexture(shape)
        self.back:SetVertexColor(STUDIO[1], STUDIO[2], STUDIO[3], RING_BACK_ALPHA)
        self.swipe:SetSwipeTexture(shape)
        self.stepX, self.stepY = 0, 0
        self.back:SetShown(style.showBack)
        self.name:SetFont(font, style.textSize, Media.Flags("OUTLINE", style.slug))
        self.time:SetFont(font, style.timerSize, Media.Flags("OUTLINE", style.slug))
        self.name:SetTextColor(ink.r, ink.g, ink.b)
        self.time:SetTextColor(ink.r, ink.g, ink.b)
        self.time:SetShown(style.showTimer)
    end
    function f:Start(item)
        self.swipe:SetCooldown(item.expires - item.duration, item.duration)
        self.name:SetText(item.text)
        if item.ink then self.name:SetTextColor(item.ink.r, item.ink.g, item.ink.b) end
    end
    function f:Paint(item, left, style)
        local c = item.colour or style.colour
        self.swipe:SetSwipeColor(c.r, c.g, c.b)
        self.time:SetText(Remaining(left, item.hideTimer))
    end
    return f
end

local function StyleNotice()
    local style = RT.Settings().notice
    notice:SetFont(Media.Font(style.font), style.size, Media.Flags("OUTLINE", style.slug))
    notice:SetTextColor(style.colour.r, style.colour.g, style.colour.b)
    StyleBacking(noticeBack, style)
    ShowBacking(noticeBack, notice:IsShown())
end

local function ShowNotice(on)
    notice:SetShown(on)
    ShowBacking(noticeBack, on)
end

local function StyleOf(kind)
    return RT.Settings()[STYLE_KEY[kind]]
end

local function Place(kind)
    local anchor, list, grow = anchors[kind], active[kind], StyleOf(kind).grow
    for i = 1, #list do
        local f = list[i].frame
        local n = i - 1
        f:ClearAllPoints()
        if grow == "Right" then
            f:SetPoint("TOPLEFT", anchor, "TOPLEFT", n * f.stepX, 0)
        elseif grow == "Left" then
            f:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -n * f.stepX, 0)
        elseif grow == "Up" then
            f:SetPoint("BOTTOM", anchor, "TOP", 0, ANCHOR_HEIGHT + n * f.stepY)
        else
            f:SetPoint("TOP", anchor, "TOP", 0, -n * f.stepY)
        end
    end
end

local function Release(kind, index)
    local item = table.remove(active[kind], index)
    item.frame:Hide()
    table.insert(pools[kind], item.frame)
    Place(kind)
end

local function Busy()
    for i = 1, #KINDS do
        if #active[KINDS[i]] > 0 then return true end
    end
    return false
end

local function OnUpdate()
    local now = GetTime()
    for k = 1, #KINDS do
        local kind = KINDS[k]
        local list, style = active[kind], StyleOf(kind)
        for i = #list, 1, -1 do
            local item = list[i]
            local left = item.expires - now
            if left <= -item.sticky then
                Release(kind, i)
            else
                if item.speakAt and left <= item.speakAt then
                    item.speakAt = nil
                    if item.sound then PlaySoundFile(item.sound, SOUND_CHANNEL) else Speak(item.speech) end
                end
                if item.countdown and left > 0 and left <= item.countdown then
                    local n = ceil(left)
                    if n ~= item.counted then
                        item.counted = n
                        Display.Count(n)
                    end
                end
                item.frame:Paint(item, left, style)
            end
        end
    end
    if not Busy() then root:SetScript("OnUpdate", nil) end
end

local function SaveAnchor(self)
    self = self.kind and self or self:GetParent()
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local px, py = UIParent:GetCenter()
    local at = RT.Settings().anchors[self.kind]
    at.x, at.y = x - px, y - py
    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "CENTER", at.x, at.y)
end

local function PlaceAnchors()
    for i = 1, #ANCHORS do
        local kind = ANCHORS[i]
        local at = RT.Settings().anchors[kind]
        anchors[kind]:ClearAllPoints()
        anchors[kind]:SetPoint("CENTER", UIParent, "CENTER", at.x, at.y)
    end
end

local function Build()
    if root then return end
    root = CreateFrame("Frame", nil, UIParent)
    root:SetFrameStrata("HIGH")
    for i = 1, #ANCHORS do
        local kind = ANCHORS[i]
        local anchor = CreateFrame("Frame", nil, root)
        anchor:SetSize(ANCHOR_WIDTH, ANCHOR_HEIGHT)
        anchor:SetMovable(true)
        anchor:SetClampedToScreen(true)
        anchor:RegisterForDrag("LeftButton")
        anchor:SetScript("OnDragStart", anchor.StartMoving)
        anchor:SetScript("OnDragStop", SaveAnchor)
        anchor.kind = kind
        local handle = CreateFrame("Frame", nil, anchor)
        handle:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT")
        handle:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT")
        handle:SetHeight(ANCHOR_HEIGHT)
        handle:EnableMouse(true)
        handle:RegisterForDrag("LeftButton")
        handle:SetScript("OnDragStart", function() anchor:StartMoving() end)
        handle:SetScript("OnDragStop", SaveAnchor)
        local fill = handle:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints()
        fill:SetColorTexture(AIR[1], AIR[2], AIR[3])
        local title = Label(handle, HANDLE_FONT, "")
        title:SetPoint("CENTER")
        title:SetTextColor(AIR_INK[1], AIR_INK[2], AIR_INK[3])
        title:SetText(ANCHOR_LABEL[kind])
        local edit = CreateFrame("Button", nil, handle)
        edit:SetPoint("LEFT", handle, "RIGHT", EDIT_GAP, 0)
        edit:SetSize(EDIT_WIDTH, ANCHOR_HEIGHT)
        local back = edit:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(AIR[1], AIR[2], AIR[3])
        local word = Label(edit, HANDLE_FONT, "")
        word:SetPoint("CENTER")
        word:SetTextColor(AIR_INK[1], AIR_INK[2], AIR_INK[3])
        word:SetText(TEXT_EDIT)
        edit:SetScript("OnClick", function() RT.Fire("AnchorEdit", kind, anchor) end)
        handle:Hide()
        anchor.handle = handle
        anchors[kind], pools[kind], active[kind] = anchor, {}, {}
    end
    notice = Label(anchors.Notice, HANDLE_FONT)
    notice:SetPoint("TOP")
    noticeBack = Backing(anchors.Notice, notice)
    ShowNotice(false)
    PlaceAnchors()
end

function Display.Anchor(kind)
    Build()
    return anchors[kind]
end

local function GlowEdges(frame)
    local glow = CreateFrame("Frame", nil, UIParent)
    glow:SetAllPoints(frame)
    glow:SetFrameStrata(frame:GetFrameStrata())
    glow:SetFrameLevel(frame:GetFrameLevel() + GLOW_LEVEL)
    glow.edges = {}
    for e = 1, 4 do glow.edges[e] = glow:CreateTexture(nil, "OVERLAY") end
    local top, bottom, left, right = unpack(glow.edges)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    top:SetHeight(GLOW_SIZE)
    bottom:SetPoint("BOTTOMLEFT")
    bottom:SetPoint("BOTTOMRIGHT")
    bottom:SetHeight(GLOW_SIZE)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(GLOW_SIZE)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(GLOW_SIZE)
    glows[frame] = glow
    return glow
end

local function RaidFrames()
    local frames = {}
    for i = 1, 40 do frames[#frames + 1] = _G["CompactRaidFrame" .. i] end
    for group = 1, 8 do
        for member = 1, 5 do frames[#frames + 1] = _G["CompactRaidGroup" .. group .. "Member" .. member] end
    end
    return frames
end

local function GlowUnits(names)
    local wanted, units = {}, {}
    for _, name in ipairs(names) do wanted[name:lower()] = true end
    for _, m in ipairs(RT.Roster()) do
        local nick = RT.Nicknames.Of(m.name)
        if wanted[m.name:lower()] or wanted[m.first:lower()] or (nick and wanted[nick:lower()]) then units["raid" .. m.index] = true end
    end
    return units
end

function Display.Glow(names, colour, seconds)
    local units = GlowUnits(names)
    if not next(units) then return end
    local c = colour or GLOW_COLOUR
    for _, frame in ipairs(RaidFrames()) do
        if not frame:IsForbidden() and frame:IsVisible() and units[frame.unit] then
            local glow = glows[frame] or GlowEdges(frame)
            for e = 1, 4 do glow.edges[e]:SetColorTexture(c.r, c.g, c.b) end
            glow:Show()
            if glow.timer then glow.timer:Cancel() end
            glow.timer = C_Timer.NewTimer(seconds, function() glow:Hide() end)
        end
    end
end

local function Item(reminder, duration, quiet)
    local S = RT.Settings()
    local hasSpell = reminder.spellID ~= nil
    local spellName = hasSpell and C_Spell.GetSpellName(reminder.spellID)
    local shown = reminder.text or (S.showSpellName and spellName) or ""
    local item = {
        kind = reminder.display or (hasSpell and S.spellDisplay) or "Text",
        text = Marked(shown),
        icon = hasSpell and C_Spell.GetSpellTexture(reminder.spellID) or nil,
        duration = duration,
        expires = GetTime() + duration,
        sticky = reminder.sticky or 0,
        hideTimer = reminder.hideTimer,
        hideSwipe = reminder.hideSwipe,
        ticks = reminder.ticks,
        colour = reminder.colour,
        ink = reminder.ink,
    }

    if not quiet then
        local tts = reminder.tts
        if tts == nil then tts = hasSpell and S.spellTTS or (not hasSpell and S.textTTS) end
        item.sound = SoundID(reminder.sound)
        if tts or item.sound then
            item.speech = type(tts) == "string" and tts or Plain(reminder.text or spellName or "")
            item.speakAt = math.min(reminder.ttsTimer or (hasSpell and S.spellTTSTimer or S.textTTSTimer), duration)
        end
        local countdown = reminder.countdown
        if not countdown or countdown == 0 then countdown = hasSpell and S.spellCountdown or S.textCountdown end
        if countdown > 0 then item.countdown = countdown end
        if reminder.glowUnits then Display.Glow(reminder.glowUnits, reminder.glowColour, duration + item.sticky) end
    end
    return item
end

function Display.Show(reminder, duration, quiet)
    Build()
    local item = Item(reminder, duration, quiet)
    local kind = item.kind
    if kind == "Circle" and active.Circle[1] then Release(kind, 1) end
    local style = StyleOf(kind)
    local frame = table.remove(pools[kind]) or build[kind](anchors[kind])
    item.frame = frame
    table.insert(active[kind], item)
    frame:Style(style)
    if frame.Start then frame:Start(item) end
    frame:Paint(item, duration, style)
    frame:Show()
    Place(kind)
    root:SetScript("OnUpdate", OnUpdate)
end

function Display.Clear()
    if not root then return end
    for k = 1, #KINDS do
        local kind = KINDS[k]
        for i = #active[kind], 1, -1 do Release(kind, i) end
    end
end

function Display.Notice(text, seconds)
    Build()
    StyleNotice()
    notice:SetText(text)
    ShowNotice(true)
    if noticeTimer then noticeTimer:Cancel() end
    noticeTimer = seconds and C_Timer.NewTimer(seconds, Display.HideNotice) or nil
end

function Display.HideNotice()
    if noticeTimer then noticeTimer:Cancel() end
    noticeTimer = nil
    if notice and not unlocked then ShowNotice(false) end
end

function Display.Restyle()
    if not root then return end
    StyleNotice()
    for k = 1, #KINDS do
        local kind = KINDS[k]
        local style = StyleOf(kind)
        for i = 1, #active[kind] do active[kind][i].frame:Style(style) end
        Place(kind)
    end
end

-- The editor's preview shows a reminder's colours, font and text at one fixed size, whatever size the display is set to.
local SAMPLE_SIZES = {
    Text = { size = 24 },
    Bar = { width = 300, height = 24, size = 13 },
    Icon = { width = 44, height = 44, size = 12, timerSize = 16 },
    Circle = { size = 56, textSize = 12, timerSize = 16 },
}
for kind, sizes in pairs(SAMPLE_SIZES) do
    setmetatable(sizes, { __index = function(_, key) return StyleOf(kind)[key] end })
end

function Display.Sample(holder, reminder, duration)
    holder.frames = holder.frames or {}
    local function Restart()
        local item = Item(reminder, duration, true)
        local kind = item.kind
        for k, frame in pairs(holder.frames) do frame:SetShown(k == kind) end
        local style = SAMPLE_SIZES[kind]
        local frame = holder.frames[kind] or build[kind](holder)
        holder.frames[kind] = frame
        item.frame = frame
        frame:Style(style)
        if frame.Start then frame:Start(item) end
        frame:ClearAllPoints()
        local below = (kind == "Icon" or kind == "Circle") and (frame.name:GetStringHeight() + NAME_GAP) / 2 or 0
        frame:SetPoint("CENTER", 0, below)
        frame:Show()
        holder.sample = item
    end
    Restart()
    holder:SetScript("OnUpdate", function()
        local item = holder.sample
        local left = item.expires - GetTime()
        if left <= -item.sticky then return Restart() end
        item.frame:Paint(item, math.max(left, 0), SAMPLE_SIZES[item.kind])
    end)
end

local function Preview()
    Display.Clear()
    for i = 1, #PREVIEW do
        local sample = PREVIEW[i]
        if Display.IsUnlocked(sample.display) then Display.Show(sample, PREVIEW_LOOP - (sample.offset or 0), true) end
    end
end

function Display.GroupShown(group)
    local saved = RT.DB().moveGroups[group.key]
    if saved == nil then return group.on == true end
    return saved
end

-- With a kind, only true while that kind's group is shown on the move bar.
function Display.IsUnlocked(kind)
    return unlocked and (kind == nil or Display.GroupShown(GROUP_OF[kind]))
end

Display.MOVE_GROUPS = GROUPS

local function ShowHandles()
    for i = 1, #ANCHORS do
        local kind = ANCHORS[i]
        local on = Display.IsUnlocked(kind)
        anchors[kind]:EnableMouse(on)
        anchors[kind].handle:SetShown(on)
    end
end

function Display.Unlock()
    if unlocked then return end
    Build()
    unlocked = true
    ShowHandles()
    Preview()
    if Display.IsUnlocked("Notice") then Display.Notice(NOTICE_SAMPLE) end
    RT.Fire("Unlocked", true)
    previewTimer = C_Timer.NewTicker(PREVIEW_LOOP, Preview)
end

function Display.Lock()
    if not unlocked then return end
    unlocked = false
    previewTimer:Cancel()
    ShowHandles()
    ShowNotice(false)
    Display.Clear()
    RT.Fire("Unlocked", false)
end

function Display.ShowGroup(group, on)
    RT.DB().moveGroups[group.key] = on
    if not unlocked then return end
    ShowHandles()
    Preview()
    if Display.IsUnlocked("Notice") then Display.Notice(NOTICE_SAMPLE) else ShowNotice(false) end
    RT.Fire("Unlocked", true)
end

RT.Listen("ProfileChanged", function()
    if root then
        PlaceAnchors()
        Display.Restyle()
    end
end)
RT.Listen("SettingsChanged", Display.Restyle)
