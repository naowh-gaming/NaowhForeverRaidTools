-- Window.lua: the main window, laid out like Naowh Forever's options window: the sidebar of sections, the top bar, a section's header and tabs, and the page each tab builds.
local _, RT = ...

local Window = {}
RT.Window = Window

local T = RT.THEME
local UI, Engine, Display = RT.UI, RT.Engine, RT.Display
local Settings = RT.Shared.Settings
local Solid, Font = RT.Solid, RT.Font

local SIDEBAR_W, TOP_H, HEAD_H, TAB_H = 240, 64, 128, 32
local BODY_W, BODY_H = UI.PAGE_WIDTH, UI.PAGE_HEIGHT
local CLAMP_SIDE = 450
local SCREEN_MARGIN = 32
local BRAND = { logo = 40, x = 12, gap = 10, nameSize = 16, subSize = 11 }
local NAV = { top = 8, step = 30, row = 28, inset = 8, gutter = 12, iconX = 14, icon = 20, labelX = 42, size = 14,
    fill = 0.3, marker = 1, bandSize = 11, bandX = 20, bandH = 28, crop = 0.08 }
local HEAD = { x = 26, crumbY = 18, crumbSize = 12, titleY = 40, titleSize = 24, subY = 86, subSize = 12, subRoom = 900 }
local TAB = { x = 26, pad = 14, size = 13, gap = 2, line = 2 }
local TOP = { gap = 18, buttonH = 32, buttonW = 110, close = 28 }
local SCROLL = { w = 6, gap = 6, step = 60, thumb = 40, alpha = 0.6 }
local FOOT_H = 28
local BAND_ALPHA, HEAD_RULE = 0.22, 2
local GLOW_ALPHA, GLOW_SIZE = 0.45, 3
local FADE_SECONDS = 0.2
local VIGNETTE, VIGNETTE_ALPHA = 140, 0.4
local WINDOW_ART = "ui-journeys-bg"
local ICONS = "Interface\\Icons\\"
-- The Forever skin's backdrop: a warm brown gradient under the game's rock, one rock for the sidebar and a second,
-- shifted one for the page so the two read as separate panes. The rock file is 1024 square.
local ROCK = "Interface\\FrameGeneral\\UI-Background-Rock"
local ROCK_TILE, ROCK_SHADE, ROCK_ALPHA = 1024, 0.55, 0.5
local ROCK_SHIFT = { u = 0.37, v = 0.61 }
local BASE_TOP = { r = 0x1b / 255, g = 0x19 / 255, b = 0x16 / 255 }
local BASE_BOTTOM = { r = 0x16 / 255, g = 0x14 / 255, b = 0x12 / 255 }
-- A raid page lights glowing cracks in that raid's colour along the seams of the Journeys art: Media\journey_veins.tga
-- is traced from that art's 792 x 432 area and laid over the page exactly as the art is, added on top. Its soft
-- glow is baked in, as the game can't blur.
local VEINS = "Interface\\AddOns\\ForeverRaidTools\\Media\\journey_veins"
local VEINS_ALPHA = 0.3
local JOURNEYS_W, JOURNEYS_H = 792, 432
-- The top bar wears Forever's bank stone (bank-frame-background-c60, its own 256 square file), which tiles.
local TOP_ART = { file = 8118796, size = 256 }
-- The side menu sits on characterupdate_background (slate fading to a warm glow), cropped to fill it. It covers only
-- the sidebar, so the Journeys art and its veins on the page stay where they are.
local SIDE_ART = { file = 5201892, width = 422, height = 708, leftTexCoord = 1 / 1024, rightTexCoord = 423 / 1024,
    topTexCoord = 293 / 1024, bottomTexCoord = 1001 / 1024 }
local SIDE_SHADE = 0.5
-- Each raid's painting in the header, drawn around a point of the picture (in its own w x h pixels) at a scale and
-- width, solid up to the knee and fading out to the right. Onyxia's is Wowhead's guide banner of her in her lair.
local PAINT = { alpha = 0.6, knee = 0.3 }
local PAINTINGS = {
    OnyxiasLair = { file = "Interface\\AddOns\\ForeverRaidTools\\Media\\onyxia_banner", w = 1920, h = 384,
        focus = { 972, 180 }, scale = 0.36, width = 700, alpha = 0.8, knee = 0.6 },
    HyjalSummit = { file = 131847, w = 2048, h = 2048, focus = { 1024, 1050 }, scale = 0.487, width = 1000 },
    BarrowDeeps = { file = 1411849, w = 512, h = 512, focus = { 197, 168 }, scale = 1.3, width = 400 },
}
-- The Forever metal rail, a shade darker than Naowh Forever's.
local RAIL = { w = 4, edge = 1, light = { r = 0x5e / 255, g = 0x4a / 255, b = 0x2e / 255 },
    dark = { r = 0x28 / 255, g = 0x16 / 255, b = 0x05 / 255 } }
local TOP_GLOW = { r = 0x3a / 255, g = 0x6e / 255, b = 0xa5 / 255, top = 0.45, bottom = 0.1 }

local TEXT_BRAND, TEXT_SUB = "NF Raid Tools", "v%s"
local TEXT_CRUMB = "NF Raid Tools  >  %s"
local TEXT_TEST, TEXT_MOVE, TEXT_LOCK, TEXT_CLOSE = "Test", "Size and Move", "Lock displays", "X"
local TEXT_COMMAND = "/frt"

local RAID_COLOUR = "ff5a5f"
local RAID_ICONS = { OnyxiasLair = "INV_Misc_Head_Dragon_Black", HyjalSummit = "Spell_Nature_Tranquility",
    BarrowDeeps = "INV_Misc_Bone_HumanSkull_01" }
local RAID_ICON = "INV_Misc_Head_Dragon_01"
local RAID_COLOURS = { OnyxiasLair = "d23a2a", HyjalSummit = "3fb34f", BarrowDeeps = "8a63d2" }

local SECTIONS = {}
for i, raid in ipairs(RT.RaidData) do
    SECTIONS[i] = { id = "raids." .. raid.key, key = raid.key, label = raid.name, band = i == 1 and "RAIDS" or nil,
        colour = RAID_COLOURS[raid.key] or RAID_COLOUR, raid = true, icon = RAID_ICONS[raid.key] or RAID_ICON,
        pages = { "raids." .. raid.key } }
end
for _, section in ipairs({
    { id = "alerts", label = "All reminders", colour = RAID_COLOUR, icon = "INV_Misc_Book_09",
        pages = { "alerts", "alerts.defaults", "alerts.speech" } },
    { id = "home", label = "Tonight", band = "PLAN", colour = "0091ed", icon = "INV_Misc_PocketWatch_01", pages = { "home", "raidlist" } },
    { id = "notes", label = "Notes", colour = "2fe6b0", icon = "INV_Misc_Note_01", pages = { "notes.shared", "notes.personal", "timeline" } },
    { id = "bossbars", label = "Boss Bars", band = "ON SCREEN", colour = "ffb341", icon = "Spell_Holy_BorrowedTime",
        pages = { "bossbars.general", "bossbars.text", "bossbars.icon", "bossbars.bars", "bossbars.emphasized",
            "bossbars.abilities", "bossbars.game" } },
    { id = "auras", label = "Auras", colour = "ffd447", icon = "Spell_Holy_WordFortitude", pages = { "aurasounds", "auratracking", "auraglows", "buffs" } },
    { id = "interrupts", label = "Interrupts", colour = "ff8c42", icon = "Ability_Kick", pages = { "interrupts" } },
    { id = "markers", label = "Marker Bar", colour = "c58cff", icon = "Ability_Hunter_SniperShot", pages = { "markers" } },
    { id = "leader", label = "Raid Leader", band = "LEADER", colour = "4db5f5", icon = "Ability_Warrior_RallyingCry",
        pages = { "raidtools", "ready", "assignments", "versions" } },
    { id = "nicknames", label = "Nicknames", colour = "7ee081", icon = "INV_Scroll_03", pages = { "nicknames" } },
    { id = "profiles", label = "Profiles", colour = "9aa1ab", icon = "INV_Misc_Head_Human_01", bottom = true, pages = { "profiles", "general" } },
}) do SECTIONS[#SECTIONS + 1] = section end
Window.BAND_ALPHA, Window.RAID_COLOURS = BAND_ALPHA, {}
for _, section in ipairs(SECTIONS) do
    local hex = section.colour
    section.colour = { r = tonumber(hex:sub(1, 2), 16) / 255, g = tonumber(hex:sub(3, 4), 16) / 255,
        b = tonumber(hex:sub(5, 6), 16) / 255 }
    if section.key then Window.RAID_COLOURS[section.key] = section.colour end
end

local frame, body, header, moveButton, veins
local reopen
local pages = {}
local current, currentSection
local tabs = {}

function Window.AddPage(id, label, page)
    page.id, page.label = id, label
    pages[id] = page
end

function Window.Settings(parent, key)
    local height = Settings.Render(parent, key, function(h) parent:SetHeight(h + UI.CONTENT_PAD) end)
    parent:SetHeight(height)
end

local function SectionOf(id)
    for _, section in ipairs(SECTIONS) do
        for _, pageID in ipairs(section.pages) do
            if pageID == id then return section end
        end
    end
end

local function ApplyScale()
    if not frame then return end
    local want = tonumber(RT.Settings().general.scale:match("%d+")) / 100
    local fitHeight = (UIParent:GetHeight() - SCREEN_MARGIN) / frame:GetHeight()
    local fitWidth = (UIParent:GetWidth() - SCREEN_MARGIN) / frame:GetWidth()
    frame:SetScale(math.min(want, fitHeight, fitWidth))
end

local function PaintNav()
    for _, section in ipairs(SECTIONS) do
        local nav, on = section.nav, section == currentSection
        nav.fill:SetShown(on)
        nav.marker:SetShown(on)
        nav.glow:SetShown(on)
        nav.label:SetTextColor(T.fg.r, T.fg.g, T.fg.b, 1)
    end
    moveButton.label:SetText(Display.IsUnlocked() and TEXT_LOCK or TEXT_MOVE)
end

local function PaintTabs()
    for i, tab in ipairs(tabs) do
        local pageID = currentSection.pages[i]
        local page = pageID and pages[pageID]
        tab:SetShown(page ~= nil and #currentSection.pages > 1)
        if page then
            tab.text:SetText(page.label)
            local on = page == current
            local ink = on and T.fg or T.muted
            tab.text:SetTextColor(ink.r, ink.g, ink.b, 1)
            tab.line:SetShown(on)
            tab.line:SetColorTexture(currentSection.colour.r, currentSection.colour.g, currentSection.colour.b, 1)
            tab.pageID = pageID
        end
    end
end

local function Leave()
    if current and current.Hide then current.Hide() end
end

local function ScrollTo(scroll, value)
    local most = math.max(0, scroll.child:GetHeight() - scroll:GetHeight())
    value = math.max(0, math.min(value, most))
    scroll:SetVerticalScroll(value)
    scroll.thumb:SetShown(most > 0)
    if most > 0 then
        local room = scroll:GetHeight() - SCROLL.thumb
        scroll.thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", SCROLL.w + SCROLL.gap, -room * value / most)
    end
end

local function SettingsPage(page)
    local parent = page.frame
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -(SCROLL.w + SCROLL.gap * 2), 0)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(BODY_W - SCROLL.w - SCROLL.gap * 2, 1)
    scroll:SetScrollChild(child)
    scroll.child = child
    scroll.thumb = Solid(parent, "ARTWORK", T.line, SCROLL.alpha)
    scroll.thumb:SetSize(SCROLL.w, SCROLL.thumb)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        ScrollTo(self, self:GetVerticalScroll() - delta * SCROLL.step)
    end)
    local below = page.Build and CreateFrame("Frame", nil, child)
    local function Fit(height)
        child:SetHeight(height + (below and page.belowHeight or 0))
        ScrollTo(scroll, scroll:GetVerticalScroll())
    end
    Fit(Settings.Render(child, page.settings, function(h) Fit(h + UI.CONTENT_PAD) end))
    if below then
        below:SetPoint("TOPLEFT", child.settingsView, "BOTTOMLEFT", -UI.PAD, 0)
        below:SetSize(child.settingsView:GetWidth() + UI.PAD * 2, page.belowHeight)
        page.Build(below, parent)
    end
    ScrollTo(scroll, 0)
end

local function PaintAlpha(x, art)
    local width, alpha = art.width, art.alpha or PAINT.alpha
    local knee = width * (art.knee or PAINT.knee)
    if x <= knee then return alpha end
    return alpha * math.max(0, (width - x) / (width - knee))
end

-- One piece: a source rect (in the picture's pixels) drawn at its place in the header, its alpha running left to right.
local function PaintPiece(art, sx0, sy0, sx1, sy1, win)
    local s = art.scale
    local dx0, dx1 = (sx0 - win.x) * s, (sx1 - win.x) * s
    local piece = header:CreateTexture(nil, "BACKGROUND", nil, -1)
    piece:SetTexture(art.file)
    piece:SetTexCoord(sx0 / art.w, sx1 / art.w, sy0 / art.h, sy1 / art.h)
    piece:SetPoint("TOPLEFT", dx0, -(sy0 - win.y) * s)
    piece:SetSize(dx1 - dx0, (sy1 - sy0) * s)
    piece:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, PaintAlpha(dx0, art)),
        CreateColor(1, 1, 1, PaintAlpha(dx1, art)))
    return piece
end

-- Cuts the painting's window out of the picture, split at the fade's knee so the solid part stays solid.
local function BuildPainting(art)
    local w, h = art.width / art.scale, HEAD_H / art.scale
    local win = { x = art.focus[1] - w / 2, y = art.focus[2] - h / 2 }
    local kneeX = win.x + w * (art.knee or PAINT.knee)
    local x0, x1 = math.max(win.x, 0), math.min(win.x + w, art.w)
    local y0, y1 = math.max(win.y, 0), math.min(win.y + h, art.h)
    local pieces = {}
    if x1 <= x0 or y1 <= y0 then return pieces end
    local cuts = { x0, x1 }
    if kneeX > x0 and kneeX < x1 then cuts = { x0, kneeX, x1 } end
    for c = 1, #cuts - 1 do pieces[c] = PaintPiece(art, cuts[c], y0, cuts[c + 1], y1, win) end
    return pieces
end

local function ShowPainting(key)
    header.paintings = header.paintings or {}
    for name, pieces in pairs(header.paintings) do
        for _, piece in ipairs(pieces) do piece:SetShown(name == key) end
    end
    local art = key and PAINTINGS[key]
    if art and not header.paintings[key] then header.paintings[key] = BuildPainting(art) end
end

local function Open(id)
    local page = pages[id]
    if current ~= page then
        Leave()
        if current then current.frame:Hide() end
    end
    if not page.frame then
        page.frame = CreateFrame("Frame", nil, body)
        page.frame:SetAllPoints()
        page.fade = page.frame:CreateAnimationGroup()
        local alpha = page.fade:CreateAnimation("Alpha")
        alpha:SetFromAlpha(0)
        alpha:SetToAlpha(1)
        alpha:SetDuration(FADE_SECONDS)
        if page.settings then SettingsPage(page) else page.Build(page.frame) end
    end
    current, currentSection = page, SectionOf(id)
    header.crumb:SetText(TEXT_CRUMB:format(currentSection.label))
    header.title:SetText(currentSection.label)
    header.sub:SetText(page.lead or "")
    local c = currentSection.colour
    RT.Gradient(header.band, c, c, BAND_ALPHA, 0)
    RT.Gradient(header.rule, c, c, 1, 0)
    veins:SetShown(currentSection.raid == true)
    veins:SetVertexColor(c.r, c.g, c.b, VEINS_ALPHA)
    ShowPainting(currentSection.key)
    if not page.frame:IsShown() then page.fade:Play() end
    page.frame:Show()
    if page.Show then page.Show() end
    PaintNav()
    PaintTabs()
end

Window.Open = Open

function UI.GoToSetting(key)
    for id, page in pairs(pages) do
        if page.settings == key then return Open(id) end
    end
end

local function ListenForEscape(self)
    if InCombatLockdown() then return end
    self:EnableKeyboard(true)
    self:SetPropagateKeyboardInput(true)
end

local function OnKeyDown(self, key)
    if InCombatLockdown() then return end
    if key ~= "ESCAPE" then return self:SetPropagateKeyboardInput(true) end
    self:Hide()
    self:SetPropagateKeyboardInput(false)
    C_Timer.After(0, function()
        if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end
    end)
end

local function Dragger(region)
    region:EnableMouse(true)
    region:RegisterForDrag("LeftButton")
    region:SetScript("OnDragStart", function() frame:StartMoving() end)
    region:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
end

local function Rule(parent, point, relative, relativePoint, horizontal)
    local rule = Solid(parent, "ARTWORK", RAIL.dark, 1)
    rule:SetPoint(point, relative, relativePoint)
    if horizontal then rule:SetHeight(1) else rule:SetWidth(1) end
    return rule
end

-- The metal rail: black edges round a light-to-dark metal core, run along the edge it is given.
local function Rail(parent, vertical, from, to)
    local rail = CreateFrame("Frame", nil, parent)
    rail:SetFrameLevel(parent:GetFrameLevel() + 5)
    local half = RAIL.w / 2
    if vertical then
        rail:SetPoint("TOPLEFT", from, "TOPRIGHT", -half, 0)
        rail:SetPoint("BOTTOMLEFT", to, "BOTTOMRIGHT", -half, 0)
        rail:SetWidth(RAIL.w)
    else
        rail:SetPoint("TOPLEFT", from, "BOTTOMLEFT", 0, half)
        rail:SetPoint("TOPRIGHT", to, "BOTTOMRIGHT", 0, half)
        rail:SetHeight(RAIL.w)
    end
    local edge = Solid(rail, "ARTWORK", { r = 0, g = 0, b = 0 }, 1)
    edge:SetAllPoints()
    local core = rail:CreateTexture(nil, "ARTWORK", nil, 1)
    core:SetColorTexture(1, 1, 1, 1)
    local light = CreateColor(RAIL.light.r, RAIL.light.g, RAIL.light.b, 1)
    local dark = CreateColor(RAIL.dark.r, RAIL.dark.g, RAIL.dark.b, 1)
    if vertical then
        core:SetPoint("TOPLEFT", RAIL.edge, 0)
        core:SetPoint("BOTTOMRIGHT", -RAIL.edge, 0)
        core:SetGradient("HORIZONTAL", light, dark)
    else
        core:SetPoint("TOPLEFT", 0, -RAIL.edge)
        core:SetPoint("BOTTOMRIGHT", 0, RAIL.edge)
        core:SetGradient("VERTICAL", dark, light)
    end
    return rail
end

-- Fills w by h with the art's middle (or its top), cropping rather than stretching it.
local function Cover(texture, info, w, h, fromTop)
    local scale = math.max(w / info.width, h / info.height)
    local l, r, t, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
    local du, dv = (r - l) * w / scale / info.width, (b - t) * h / scale / info.height
    local u = l + ((r - l) - du) / 2
    local v = fromTop and t or t + ((b - t) - dv) / 2
    texture:SetTexture(info.file)
    texture:SetTexCoord(u, u + du, v, v + dv)
end

-- A tiled pane over the given box (the rock unless file says otherwise), at the art's own size from a shifted start.
local function Rock(left, top, w, h, sublevel, shift, file, tile)
    tile = tile or ROCK_TILE
    local rock = frame:CreateTexture(nil, "BACKGROUND", nil, sublevel)
    rock:SetPoint("TOPLEFT", left, -top)
    rock:SetSize(w, h)
    rock:SetTexture(file or ROCK, "REPEAT", "REPEAT")
    local u, v = shift and shift.u or 0, shift and shift.v or 0
    rock:SetTexCoord(u, u + w / tile, v, v + h / tile)
    return rock
end

local function Backdrop()
    local w, h = frame:GetWidth(), frame:GetHeight()
    local base = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    base:SetAllPoints()
    base:SetColorTexture(1, 1, 1, 1)
    base:SetGradient("VERTICAL", CreateColor(BASE_BOTTOM.r, BASE_BOTTOM.g, BASE_BOTTOM.b, 1),
        CreateColor(BASE_TOP.r, BASE_TOP.g, BASE_TOP.b, 1))
    Rock(0, 0, SIDEBAR_W, h, -7):SetVertexColor(ROCK_SHADE, ROCK_SHADE, ROCK_SHADE, ROCK_ALPHA)
    Rock(SIDEBAR_W, 0, w - SIDEBAR_W, h, -7, ROCK_SHIFT):SetVertexColor(ROCK_SHADE, ROCK_SHADE, ROCK_SHADE, ROCK_ALPHA)
    local info = C_Texture.GetAtlasInfo(WINDOW_ART)
    if info then
        local art = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
        art:SetAllPoints()
        Cover(art, info, w, h)
    end
    veins = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
    veins:SetPoint("TOPLEFT", SIDEBAR_W, -TOP_H)
    veins:SetPoint("BOTTOMRIGHT")
    veins:SetTexture(VEINS)
    local cover = math.max(w / JOURNEYS_W, h / JOURNEYS_H)
    local du, dv = w / cover / JOURNEYS_W, h / cover / JOURNEYS_H
    local u0, v0 = (1 - du) / 2, (1 - dv) / 2
    veins:SetTexCoord(u0 + du * SIDEBAR_W / w, u0 + du, v0 + dv * TOP_H / h, v0 + dv)
    veins:SetBlendMode("ADD")
    veins:Hide()
    Rock(0, 0, w, TOP_H, -5, nil, TOP_ART.file, TOP_ART.size)
    local side = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
    side:SetPoint("TOPLEFT", 0, -TOP_H)
    side:SetSize(SIDEBAR_W, h - TOP_H)
    Cover(side, SIDE_ART, SIDEBAR_W, h - TOP_H)
    side:SetVertexColor(SIDE_SHADE, SIDE_SHADE, SIDE_SHADE)
    local glow = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
    glow:SetPoint("TOPLEFT")
    glow:SetPoint("TOPRIGHT")
    glow:SetHeight(TOP_H)
    glow:SetColorTexture(1, 1, 1, 1)
    glow:SetGradient("VERTICAL", CreateColor(TOP_GLOW.r, TOP_GLOW.g, TOP_GLOW.b, TOP_GLOW.bottom),
        CreateColor(TOP_GLOW.r, TOP_GLOW.g, TOP_GLOW.b, TOP_GLOW.top))
end

local function NavButton(side, section, y)
    local nav = CreateFrame("Button", nil, side)
    nav:SetPoint("TOPLEFT", NAV.inset, y)
    nav:SetPoint("RIGHT", -NAV.gutter, 0)
    nav:SetHeight(NAV.row)
    local c = section.colour
    nav.fill = nav:CreateTexture(nil, "BACKGROUND")
    nav.fill:SetAllPoints()
    nav.fill:SetColorTexture(1, 1, 1, 1)
    RT.Gradient(nav.fill, c, c, NAV.fill, 0)
    nav.hover = Solid(nav, "BACKGROUND", T.fg, 0.04)
    nav.hover:SetAllPoints()
    nav.hover:Hide()
    nav.marker = Solid(nav, "ARTWORK", c, 1)
    nav.marker:SetPoint("TOPLEFT")
    nav.marker:SetPoint("BOTTOMLEFT")
    nav.marker:SetWidth(NAV.marker)
    nav.icon = nav:CreateTexture(nil, "ARTWORK")
    nav.icon:SetTexture(ICONS .. section.icon)
    nav.icon:SetTexCoord(NAV.crop, 1 - NAV.crop, NAV.crop, 1 - NAV.crop)
    nav.icon:SetSize(NAV.icon, NAV.icon)
    nav.icon:SetPoint("LEFT", NAV.iconX, 0)
    nav.glow = Solid(nav, "BORDER", c, GLOW_ALPHA)
    nav.glow:SetPoint("TOPLEFT", nav.icon, "TOPLEFT", -GLOW_SIZE, GLOW_SIZE)
    nav.glow:SetPoint("BOTTOMRIGHT", nav.icon, "BOTTOMRIGHT", GLOW_SIZE, -GLOW_SIZE)
    nav.label = Font(nav, NAV.size)
    nav.label:SetPoint("LEFT", NAV.labelX, 0)
    nav.label:SetText(section.label)
    nav:SetScript("OnEnter", function(self) self.hover:SetShown(section ~= currentSection) end)
    nav:SetScript("OnLeave", function(self) self.hover:Hide() end)
    nav:SetScript("OnClick", function(self)
        self.hover:Hide()
        Open(section.pages[1])
    end)
    section.nav = nav
end

local function BuildSidebar()
    local side = CreateFrame("Frame", nil, frame)
    side:SetPoint("TOPLEFT")
    side:SetPoint("BOTTOMLEFT")
    side:SetWidth(SIDEBAR_W)
    Rail(frame, true, side, side):SetPoint("TOPLEFT", side, "TOPRIGHT", -RAIL.w / 2, -(TOP_H + RAIL.w / 2))

    local brand = CreateFrame("Frame", nil, side)
    brand:SetPoint("TOPLEFT")
    brand:SetPoint("TOPRIGHT")
    brand:SetHeight(TOP_H)
    Dragger(brand)
    local logo = brand:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(RT.MEDIA.logo, nil, nil, "TRILINEAR")
    logo:SetSize(BRAND.logo, BRAND.logo)
    logo:SetPoint("LEFT", BRAND.x, 0)
    local name = Font(brand, BRAND.nameSize)
    name:SetPoint("BOTTOMLEFT", logo, "RIGHT", BRAND.gap, 1)
    name:SetText(TEXT_BRAND)
    local version = Font(brand, BRAND.subSize, nil, T.muted)
    version:SetPoint("TOPLEFT", logo, "RIGHT", BRAND.gap, -1)
    version:SetText(TEXT_SUB:format(RT.VERSION))

    local y = -(TOP_H + NAV.top)
    for _, section in ipairs(SECTIONS) do
        if section.band then
            local band = Font(side, NAV.bandSize, nil, T.muted)
            band:SetPoint("TOPLEFT", NAV.bandX, y - NAV.bandH + NAV.bandSize + 6)
            band:SetText(section.band)
            y = y - NAV.bandH
        end
        if not section.bottom then
            NavButton(side, section, y)
            y = y - NAV.step
        end
    end

    local foot = Font(side, BRAND.subSize, nil, T.muted)
    foot:SetPoint("BOTTOMLEFT", BRAND.x, (FOOT_H - BRAND.subSize) / 2)
    foot:SetText(TEXT_COMMAND)
    local footRule = Rule(side, "BOTTOMLEFT", side, "BOTTOMLEFT", true)
    footRule:SetPoint("BOTTOMLEFT", 0, FOOT_H)
    footRule:SetPoint("BOTTOMRIGHT", 0, FOOT_H)
    for _, section in ipairs(SECTIONS) do
        if section.bottom then
            NavButton(side, section, 0)
            section.nav:ClearAllPoints()
            section.nav:SetPoint("BOTTOMLEFT", NAV.inset, FOOT_H + (NAV.step - NAV.row))
            section.nav:SetPoint("RIGHT", -NAV.gutter, 0)
        end
    end
end

local function BuildTop()
    local top = CreateFrame("Frame", nil, frame)
    top:SetPoint("TOPLEFT", SIDEBAR_W, 0)
    top:SetPoint("TOPRIGHT")
    top:SetHeight(TOP_H)
    Dragger(top)
    local close = RT.Button(top, TEXT_CLOSE, TOP.close, TOP.close, function() frame:Hide() end, true)
    close:SetPoint("RIGHT", -TOP.gap, 0)
    moveButton = RT.Button(top, TEXT_MOVE, TOP.buttonW, TOP.buttonH, function() Window.Move() end)
    moveButton:SetPoint("RIGHT", close, "LEFT", -TOP.gap, 0)
    local test = RT.Button(top, TEXT_TEST, TOP.buttonW, TOP.buttonH, function()
        if current.Save then current.Save() end
        Engine.Test()
    end, true)
    test:SetPoint("RIGHT", moveButton, "LEFT", -TOP.gap, 0)

    header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", SIDEBAR_W, -TOP_H)
    header:SetPoint("TOPRIGHT", 0, -TOP_H)
    header:SetHeight(HEAD_H)
    Dragger(header)
    header.crumb = Font(header, HEAD.crumbSize, nil, T.muted)
    header.crumb:SetPoint("TOPLEFT", HEAD.x, -HEAD.crumbY)
    header.title = Font(header, HEAD.titleSize)
    header.title:SetPoint("TOPLEFT", HEAD.x, -HEAD.titleY)
    header.sub = Font(header, HEAD.subSize, nil, T.muted)
    header.sub:SetPoint("TOPLEFT", HEAD.x, -HEAD.subY)
    header.sub:SetWidth(HEAD.subRoom)
    header.sub:SetJustifyH("LEFT")
    header.band = header:CreateTexture(nil, "BACKGROUND")
    header.band:SetAllPoints()
    header.band:SetColorTexture(1, 1, 1, 1)
    header.rule = header:CreateTexture(nil, "ARTWORK")
    header.rule:SetPoint("BOTTOMLEFT")
    header.rule:SetPoint("BOTTOMRIGHT")
    header.rule:SetHeight(HEAD_RULE)
    header.rule:SetColorTexture(1, 1, 1, 1)

    local strip = CreateFrame("Frame", nil, frame)
    strip:SetPoint("TOPLEFT", header, "BOTTOMLEFT")
    strip:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT")
    strip:SetHeight(TAB_H)
    Rule(strip, "BOTTOMLEFT", strip, "BOTTOMLEFT", true):SetPoint("BOTTOMRIGHT")
    local most = 0
    for _, section in ipairs(SECTIONS) do most = math.max(most, #section.pages) end
    for i = 1, most do
        local tab = CreateFrame("Button", nil, strip)
        tab:SetHeight(TAB_H)
        tab.text = Font(tab, TAB.size, nil, T.muted)
        -- Tabs size from their text's anchors: GetStringWidth reads 0 before the font has drawn.
        if i == 1 then
            tab.text:SetPoint("LEFT", strip, "BOTTOMLEFT", TAB.x + TAB.pad, TAB_H / 2)
        else
            tab.text:SetPoint("LEFT", tabs[i - 1], "RIGHT", TAB.gap + TAB.pad, 0)
        end
        tab:SetPoint("LEFT", tab.text, "LEFT", -TAB.pad, 0)
        tab:SetPoint("RIGHT", tab.text, "RIGHT", TAB.pad, 0)
        tab.line = Solid(tab, "ARTWORK", T.accent, 1)
        tab.line:SetPoint("BOTTOMLEFT")
        tab.line:SetPoint("BOTTOMRIGHT")
        tab.line:SetHeight(TAB.line)
        tab:SetScript("OnClick", function(self) Open(self.pageID) end)
        tabs[i] = tab
    end

    body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", strip, "BOTTOMLEFT")
    body:SetSize(BODY_W, BODY_H)
end

local function Build()
    frame = CreateFrame("Frame", "ForeverRaidToolsWindow", UIParent)
    frame:SetSize(SIDEBAR_W + BODY_W, TOP_H + HEAD_H + TAB_H + BODY_H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:SetClampRectInsets(CLAMP_SIDE, -CLAMP_SIDE, 0, HEAD_H + TAB_H + BODY_H)
    frame:EnableMouse(true)
    Backdrop()
    Display.FrameBorder(frame)
    local clear, dark = CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, VIGNETTE_ALPHA)
    for _, edge in ipairs({ { "TOPRIGHT", "BOTTOMRIGHT", "HORIZONTAL", clear, dark },
        { "BOTTOMLEFT", "BOTTOMRIGHT", "VERTICAL", dark, clear } }) do
        local shade = frame:CreateTexture(nil, "BACKGROUND", nil, 4)
        shade:SetPoint(edge[1])
        shade:SetPoint(edge[2])
        if edge[3] == "HORIZONTAL" then shade:SetWidth(VIGNETTE) else shade:SetHeight(VIGNETTE) end
        shade:SetColorTexture(1, 1, 1, 1)
        shade:SetGradient(edge[3], edge[4], edge[5])
    end
    BuildSidebar()
    BuildTop()
    local topBar = CreateFrame("Frame", nil, frame)
    topBar:SetPoint("TOPLEFT")
    topBar:SetPoint("TOPRIGHT")
    topBar:SetHeight(TOP_H)
    Rail(frame, false, topBar, topBar)

    frame:SetScript("OnHide", function()
        Leave()
        Display.Lock()
    end)
    frame:SetScript("OnShow", function(self)
        reopen = false
        ListenForEscape(self)
        ApplyScale()
    end)
    frame:SetScript("OnKeyDown", OnKeyDown)
    ListenForEscape(frame)
    ApplyScale()
end

RT.Listen("SettingsChanged", ApplyScale)
RT.Listen("ProfileChanged", ApplyScale)

RT.Listen("Unlocked", function()
    if frame then PaintNav() end
    if reopen and not Display.IsUnlocked() then
        reopen = false
        -- A boss pull also locks the displays; the window stays away for the fight.
        if not C_InstanceEncounter.IsEncounterInProgress() then
            frame:Show()
            Open(current.id)
        end
    end
end)

-- Size and Move puts the window away while the displays are placed, and brings it back on Save and exit.
function Window.Move()
    if Display.IsUnlocked() then return Display.Lock() end
    reopen = frame ~= nil and frame:IsShown()
    if reopen then frame:Hide() end
    Display.Unlock()
end

function Window.Frame()
    return frame
end

function Window.Toggle()
    if not frame then
        Build()
        Open("home")
        return
    end
    frame:SetShown(not frame:IsShown())
    if frame:IsShown() then Open(current.id) end
end

-- The kit's rows call this for Naowh Forever's EllesmereUI warnings; Raid Tools has none.
function Settings.EllesmereClash() end
