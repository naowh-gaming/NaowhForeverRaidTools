-- BossAuras.lua: the Auras view of a boss page: sounds for that boss's debuffs, and the switch for the boss debuffs icon row.
local _, RT = ...

local AuraSounds, AuraTracking, UI = RT.AuraSounds, RT.AuraTracking, RT.UI
local Paint, Label, Button, Well = UI.Paint, UI.Label, UI.Button, UI.Well
local PANEL2, RULE, INK, MUTE = UI.PANEL2, UI.RULE, UI.INK, UI.MUTE
local GAP = UI.GAP

local CARD_PAD = 12
local ROW_HEIGHT, MAX_ROWS = 28, 8
local ICON_SIZE = 20
local ICON_CARD_HEIGHT = 104
local NAME_WIDTH, EVENT_WIDTH, SOUND_WIDTH, STATE_WIDTH = 210, 95, 105, 80
local ID_WIDTH = 110
local HEAD_TOP = UI.HEAD_SIZE + UI.BODY_SIZE + GAP * 4
local STATE = {
    on = { "On", UI.GOOD },
    off = { "Off right now", MUTE },
    rejected = { "Refused", UI.BAD },
}

local TEXT_TITLE = "%s AURAS"
local TEXT_SUB = "Sounds for this boss's debuffs, and the icon row that shows them."
local TEXT_SOUNDS = "DEBUFF SOUNDS"
local TEXT_SOUNDS_NOTE = "Plays when the debuff lands on you, gains a stack or drops off. The game plays it, so it works in combat. "
    .. "Switches and the full list are under Auras > Sounds."
local TEXT_NONE = "No sounds for this boss yet. Type a debuff's spell ID below, pick a sound and press Add."
local TEXT_MORE = "%d more under Auras > Sounds."
local TEXT_SPELL_ID, TEXT_EVENT, TEXT_SOUND = "SPELL ID", "WHEN", "SOUND"
local TEXT_ADD, TEXT_REMOVE, TEXT_PLAY = "Add", "Remove", "Play"
local TEXT_ROW = "%s  (%d)"
local TEXT_SPELL = "Spell %d"
local TEXT_ICONS = "BOSS DEBUFFS ON ME"
local TEXT_ICONS_TOGGLE = "Show every boss debuff on me as icons"
local TEXT_ICONS_NOTE = "The game does not let addons pick one debuff on a player, so this row shows every boss debuff, for all bosses. "
    .. "Place it with Size and Move; change it under Auras > Tracking."

function UI.BossAuras(parent)
    local pane = CreateFrame("Frame", nil, parent)
    local boss, rows, none, more, idBox, eventDropdown, soundDropdown, iconToggle

    local title = Label(pane, UI.HEAD_SIZE, INK)
    title:SetPoint("TOPLEFT")
    local sub = Label(pane, UI.BODY_SIZE, MUTE)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    sub:SetText(TEXT_SUB)

    local function Render()
        title:SetText(TEXT_TITLE:format(boss.name:upper()))
        local mine = {}
        for _, entry in ipairs(AuraSounds.List()) do
            if entry.boss == boss.name then mine[#mine + 1] = entry end
        end
        for i = 1, MAX_ROWS do
            local row, entry = rows[i], mine[i]
            row:SetShown(entry ~= nil)
            if entry then
                local state = STATE[AuraSounds.Status(entry)]
                row.entry = entry
                row.icon:SetTexture(C_Spell.GetSpellTexture(entry.spellID))
                row.name:SetText(TEXT_ROW:format(C_Spell.GetSpellName(entry.spellID) or TEXT_SPELL:format(entry.spellID), entry.spellID))
                row.event:SetText(entry.event)
                row.sound:SetText(entry.sound)
                row.state:SetText(state[1])
                row.state:SetTextColor(state[2][1], state[2][2], state[2][3])
            end
        end
        none:SetShown(#mine == 0)
        more:SetShown(#mine > MAX_ROWS)
        more:SetText(TEXT_MORE:format(#mine - MAX_ROWS))
        local display = AuraTracking.BossDebuffs()
        iconToggle:SetValue(display ~= nil and display.enabled)
    end

    local function OnAdd()
        local spellID = tonumber(idBox:GetText())
        if not spellID or spellID <= 0 then
            idBox:SetFocus()
            return
        end
        AuraSounds.Add(math.floor(spellID), eventDropdown.value, soundDropdown.value, 0, boss.name)
        idBox:SetText("")
        idBox:ClearFocus()
    end

    local sounds = CreateFrame("Frame", nil, pane, "BackdropTemplate")
    sounds:SetPoint("TOPLEFT", 0, -HEAD_TOP)
    sounds:SetPoint("BOTTOMRIGHT", 0, ICON_CARD_HEIGHT + GAP)
    Paint(sounds, PANEL2, RULE)
    local heading = Label(sounds, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", CARD_PAD, -CARD_PAD)
    heading:SetText(TEXT_SOUNDS)
    local note = Label(sounds, UI.SMALL_SIZE + 1, MUTE)
    note:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -GAP)
    note:SetPoint("RIGHT", -CARD_PAD, 0)
    note:SetText(TEXT_SOUNDS_NOTE)

    local top = CARD_PAD + UI.BODY_SIZE + GAP * 2 + (UI.SMALL_SIZE + 3) * 2 + GAP
    rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, sounds)
        row:SetPoint("TOPLEFT", CARD_PAD, -(top + (i - 1) * ROW_HEIGHT))
        row:SetPoint("RIGHT", -CARD_PAD, 0)
        row:SetHeight(ROW_HEIGHT)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(ICON_SIZE, ICON_SIZE)
        row.icon:SetPoint("LEFT")
        local x = ICON_SIZE + GAP
        local function Cell(width, colour)
            local cell = Label(row, UI.BODY_SIZE, colour)
            cell:SetPoint("LEFT", x, 0)
            cell:SetWidth(width - GAP)
            cell:SetWordWrap(false)
            x = x + width
            return cell
        end
        row.name = Cell(NAME_WIDTH, INK)
        row.event = Cell(EVENT_WIDTH, MUTE)
        row.sound = Cell(SOUND_WIDTH, INK)
        row.state = Cell(STATE_WIDTH, MUTE)
        local remove = Button(row, TEXT_REMOVE, false, function() AuraSounds.Remove(row.entry) end)
        remove:SetPoint("RIGHT")
        local play = Button(row, TEXT_PLAY, false, function() AuraSounds.Play(row.entry.sound) end)
        play:SetPoint("RIGHT", remove, "LEFT", -GAP, 0)
        rows[i] = row
    end
    none = Label(sounds, UI.BODY_SIZE, MUTE)
    none:SetPoint("TOPLEFT", CARD_PAD, -(top + 6))
    none:SetText(TEXT_NONE)
    more = Label(sounds, UI.SMALL_SIZE + 1, MUTE)
    more:SetPoint("TOPLEFT", CARD_PAD, -(top + MAX_ROWS * ROW_HEIGHT + 4))

    local x = CARD_PAD
    local function Caption(text, width)
        local label = Label(sounds, UI.SMALL_SIZE, MUTE)
        label:SetPoint("BOTTOMLEFT", x, CARD_PAD + UI.BUTTON_HEIGHT + 4)
        label:SetText(text)
        local at = x
        x = x + width + GAP
        return at
    end
    local idWell = Well(sounds)
    idWell:SetWidth(ID_WIDTH)
    idWell:SetPoint("BOTTOMLEFT", Caption(TEXT_SPELL_ID, ID_WIDTH), CARD_PAD)
    idBox = idWell.box
    idBox:SetScript("OnEnterPressed", OnAdd)
    eventDropdown = UI.Dropdown(sounds, AuraSounds.EVENTS, nil, function() end)
    eventDropdown:SetWidth(EVENT_WIDTH + GAP * 2)
    eventDropdown:SetPoint("BOTTOMLEFT", Caption(TEXT_EVENT, EVENT_WIDTH + GAP * 2), CARD_PAD)
    soundDropdown = UI.Dropdown(sounds, AuraSounds.SOUNDS, nil, AuraSounds.Play)
    soundDropdown:SetWidth(SOUND_WIDTH + GAP * 2)
    soundDropdown:SetPoint("BOTTOMLEFT", Caption(TEXT_SOUND, SOUND_WIDTH + GAP * 2), CARD_PAD)
    local add = Button(sounds, TEXT_ADD, true, OnAdd)
    add:SetPoint("BOTTOMLEFT", x, CARD_PAD)

    local icons = CreateFrame("Frame", nil, pane, "BackdropTemplate")
    icons:SetPoint("BOTTOMLEFT")
    icons:SetPoint("BOTTOMRIGHT")
    icons:SetHeight(ICON_CARD_HEIGHT)
    Paint(icons, PANEL2, RULE)
    local iconHeading = Label(icons, UI.BODY_SIZE, INK)
    iconHeading:SetPoint("TOPLEFT", CARD_PAD, -CARD_PAD)
    iconHeading:SetText(TEXT_ICONS)
    iconToggle = UI.Toggle(icons, function(on)
        local display = AuraTracking.BossDebuffs() or AuraTracking.AddBossDebuffs()
        display.enabled = on
        RT.Fire("SettingsChanged")
    end)
    iconToggle:SetPoint("TOPLEFT", iconHeading, "BOTTOMLEFT", 0, -GAP * 2)
    local iconLabel = Label(icons, UI.BODY_SIZE, INK)
    iconLabel:SetPoint("LEFT", iconToggle, "RIGHT", GAP, 0)
    iconLabel:SetText(TEXT_ICONS_TOGGLE)
    local iconNote = Label(icons, UI.SMALL_SIZE + 1, MUTE)
    iconNote:SetPoint("TOPLEFT", iconToggle, "BOTTOMLEFT", 0, -GAP * 2)
    iconNote:SetPoint("RIGHT", -CARD_PAD, 0)
    iconNote:SetText(TEXT_ICONS_NOTE)

    function pane:ShowBoss(b)
        boss = b
        self:Show()
        Render()
    end

    local function RefreshIfShown()
        if boss and pane:IsVisible() then Render() end
    end
    RT.Listen("AuraSoundsChanged", RefreshIfShown)
    RT.Listen("SettingsChanged", RefreshIfShown)
    RT.Listen("ProfileChanged", RefreshIfShown)
    pane:Hide()
    return pane
end
