-- NicknamesPage.lua: the Nicknames screen: who nicknames are shared with as a settings card, your own nickname, and the list of known nicknames.
local _, RT = ...

local Nicknames, UI = RT.Nicknames, RT.UI
local Paint, Label, Button, Well = UI.Paint, UI.Label, UI.Button, UI.Well
local PANEL2, RULE, INK, MUTE = UI.PANEL2, UI.RULE, UI.INK, UI.MUTE
local PAD, GAP = UI.PAD, UI.GAP

local KEY = "Nicknames"
local BELOW_HEIGHT = 480
local MINE_HEIGHT = 76
local PANEL_PAD = 12
local ROW_HEIGHT = 28
local MAX_ROWS = 9
local NAME_WIDTH, NICK_WIDTH = 240, 200
local SHARE = { "Raid", "Guild", "Both", "Nobody" }

local LEAD = "One name per player across all their characters. A reminder that tags a nickname reaches whichever character is in the raid."
local TEXT_MINE = "YOUR NICKNAME"
local TEXT_MINE_NOTE = "Up to 25 characters, no spaces. The same on all your characters."
local TEXT_KNOWN = "KNOWN NICKNAMES"
local TEXT_KNOWN_NOTE = "Filled in by players who share theirs with you. You can also add them by hand. Kept for all your profiles."
local TEXT_CHARACTER, TEXT_NICKNAME = "CHARACTER", "NICKNAME"
local TEXT_ADD, TEXT_REMOVE, TEXT_IMPORT, TEXT_WIPE = "Add", "Remove", "Import", "Wipe"
local TEXT_CONFIRM_WIPE = "Wipe every known nickname?"
local TEXT_NONE = "No nicknames yet."
local TEXT_COUNT = "%d to %d of %d"
local TEXT_IMPORT_TITLE = "IMPORT NICKNAMES"
local TEXT_IMPORT_HELP = "One per line: Character name = Nickname"
local TEXT_IMPORTED = "Imported %d nicknames."

local GROUPS = {
    { title = "NICKNAMES", note = "Sent when you join a raid and when you log in.", rows = {
        { "toggle", "enabled", "Use nicknames" },
        { "dropdown", "share", "Share mine with", SHARE },
        { "dropdown", "accept", "Accept from", SHARE },
        { "toggle", "raidFrames", "Show them on the default raid frames" },
    } },
}

local page, known, rows, none, count, mineBox, nameBox, nickBox, wipeButton, popup
local offset = 0

local function RenderKnown()
    local list = Nicknames.List()
    offset = math.max(0, math.min(offset, #list - MAX_ROWS))
    for i = 1, MAX_ROWS do
        local row, entry = rows[i], list[offset + i]
        row:SetShown(entry ~= nil)
        if entry then
            row.key = entry.key
            row.name:SetText(entry.name)
            row.nick:SetText(entry.nick)
        end
    end
    none:SetShown(#list == 0)
    count:SetShown(#list > MAX_ROWS)
    count:SetText(TEXT_COUNT:format(offset + 1, math.min(offset + MAX_ROWS, #list), #list))
end

local function Refresh()
    if not mineBox:HasFocus() then mineBox:SetText(Nicknames.Mine()) end
    RenderKnown()
end

local function OnAdd()
    if not Nicknames.Set(nameBox:GetText(), nickBox:GetText()) then return end
    nameBox:SetText("")
    nickBox:SetText("")
end

local function OnWipe()
    UI.Confirm(TEXT_CONFIRM_WIPE, Nicknames.Wipe)
end

local function BuildMine()
    local panel = CreateFrame("Frame", nil, page, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", PAD, 0)
    panel:SetPoint("RIGHT", -PAD, 0)
    panel:SetHeight(MINE_HEIGHT)
    Paint(panel, PANEL2, RULE)
    local heading = Label(panel, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    heading:SetText(TEXT_MINE)
    local note = Label(panel, UI.SMALL_SIZE + 1, MUTE)
    note:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -GAP)
    note:SetText(TEXT_MINE_NOTE)
    local well = Well(panel)
    well:SetPoint("BOTTOMLEFT", PANEL_PAD, PANEL_PAD)
    well:SetWidth(NICK_WIDTH)
    mineBox = well.box
    mineBox:SetMaxLetters(Nicknames.MAX_LETTERS)
    mineBox:SetScript("OnEditFocusLost", function(self) Nicknames.SetMine(strtrim(self:GetText())) end)
    return panel
end

local function BuildKnown(above)
    known = CreateFrame("Frame", nil, page, "BackdropTemplate")
    known:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP * 2)
    known:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    Paint(known, PANEL2, RULE)
    local heading = Label(known, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    heading:SetText(TEXT_KNOWN)
    local note = Label(known, UI.SMALL_SIZE + 1, MUTE)
    note:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -GAP)
    note:SetText(TEXT_KNOWN_NOTE)
    wipeButton = Button(known, TEXT_WIPE, false, OnWipe)
    wipeButton.fixed = true
    wipeButton:SetWidth(70)
    wipeButton:SetPoint("TOPRIGHT", -PANEL_PAD, -PANEL_PAD)
    local import = Button(known, TEXT_IMPORT, false, function()
        popup:Open({ title = TEXT_IMPORT_TITLE, help = TEXT_IMPORT_HELP, button = TEXT_IMPORT, onDone = function(text)
            RT.Print(TEXT_IMPORTED:format(Nicknames.Import(text)))
        end })
    end)
    import:SetPoint("RIGHT", wipeButton, "LEFT", -GAP, 0)

    local top = PANEL_PAD + UI.BODY_SIZE + GAP + UI.SMALL_SIZE + 3 + GAP * 2
    rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, known)
        row:SetPoint("TOPLEFT", PANEL_PAD, -(top + (i - 1) * ROW_HEIGHT))
        row:SetPoint("RIGHT", -PANEL_PAD, 0)
        row:SetHeight(ROW_HEIGHT)
        row.name = Label(row, UI.BODY_SIZE, INK)
        row.name:SetPoint("LEFT")
        row.name:SetWidth(NAME_WIDTH)
        row.name:SetWordWrap(false)
        row.nick = Label(row, UI.BODY_SIZE, UI.AIR)
        row.nick:SetPoint("LEFT", NAME_WIDTH + GAP, 0)
        row.remove = Button(row, TEXT_REMOVE, false, function() Nicknames.Remove(row.key) end)
        row.remove:SetPoint("RIGHT")
        row.nick:SetPoint("RIGHT", row.remove, "LEFT", -GAP * 3, 0)
        row.nick:SetWordWrap(false)
        rows[i] = row
    end
    none = Label(known, UI.BODY_SIZE, MUTE)
    none:SetPoint("TOPLEFT", PANEL_PAD, -(top + 6))
    none:SetText(TEXT_NONE)
    known:EnableMouseWheel(true)
    known:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta
        RenderKnown()
    end)

    local nameLabel = Label(known, UI.SMALL_SIZE, MUTE)
    nameLabel:SetPoint("BOTTOMLEFT", PANEL_PAD, PANEL_PAD + UI.BUTTON_HEIGHT + 4)
    nameLabel:SetText(TEXT_CHARACTER)
    local nameWell = Well(known)
    nameWell:SetPoint("BOTTOMLEFT", PANEL_PAD, PANEL_PAD)
    nameWell:SetWidth(NAME_WIDTH)
    nameBox = nameWell.box
    local nickLabel = Label(known, UI.SMALL_SIZE, MUTE)
    nickLabel:SetPoint("BOTTOMLEFT", PANEL_PAD + NAME_WIDTH + GAP, PANEL_PAD + UI.BUTTON_HEIGHT + 4)
    nickLabel:SetText(TEXT_NICKNAME)
    local nickWell = Well(known)
    nickWell:SetPoint("BOTTOMLEFT", nameWell, "BOTTOMRIGHT", GAP, 0)
    nickWell:SetWidth(NICK_WIDTH)
    nickBox = nickWell.box
    nickBox:SetMaxLetters(Nicknames.MAX_LETTERS)
    nameBox:SetScript("OnEnterPressed", OnAdd)
    nickBox:SetScript("OnEnterPressed", OnAdd)
    local add = Button(known, TEXT_ADD, true, OnAdd)
    add:SetPoint("BOTTOMLEFT", nickWell, "BOTTOMRIGHT", GAP, 0)
    count = Label(known, UI.SMALL_SIZE + 1, MUTE)
    count:SetPoint("BOTTOMRIGHT", -PANEL_PAD, PANEL_PAD + 6)
end

local function Build(parent, holder)
    page = parent
    BuildKnown(BuildMine())
    popup = UI.TextPopup(holder, "ForeverRaidToolsNicknamePopupScroll")
end

local function RefreshIfShown()
    if page and page:IsVisible() then Refresh() end
end

UI.DeclareGroups(KEY, RT.SettingsStore("nicknames"), GROUPS)
RT.Window.AddPage("nicknames", "Nicknames", { settings = KEY, lead = LEAD, Build = Build, belowHeight = BELOW_HEIGHT,
    Show = Refresh })
RT.Listen("ProfileChanged", RefreshIfShown)
RT.Listen("NicknamesChanged", RefreshIfShown)
