-- BuffRow.lua: the row of missing buff and consumable icons in raids. Click one to use or cast it, hover to pick another item, middle-click to hide it until reload.
local _, RT = ...

local Display = RT.Display
local R = RT.Buffs
local D = RT.BuffData
local S = RT.SettingsStore("buffs")
local Left, Secret, GROUP_UNIT = R.Left, R.Secret, R.GROUP_UNIT

local QUEUE_DELAY = 0.3
local ELIXIR_ICON = 13454
local WAKE_PAD, WAKE_SAME = 0.1, 0.01
local RANGE_INTERVAL = 0.5
local RANGE_DIM = 0.35
local MAIN_HAND, OFF_HAND = 16, 17
local GAP, CROP = 4, 0.07
local COUNT_SIZE, COUNT_INSET = 14, 2
local MENU_COLS, MENU_CELL, MENU_PAD, MENU_GAP = 8, 32, 4, 2
local LEAVE_DELAY = 0.15
local HIGHLIGHT_ALPHA = 0.25
local ITEM_LINK = "item:"
local WEAPON_MACRO = "/use item:%d\n/use %d"
local RANGE_COUNT = "%d/%d"
local TEXT_HANDS = "Left-click: main hand. Right-click: off hand."
local PREVIEW = {
    { spell = D.WELL_FED[1] }, { item = D.FLASKS.items[1] }, { item = ELIXIR_ICON },
    { item = D.SCROLLS[4].items[4], count = 2 }, { raid = true, count = 3 },
}

local frame, popup, pending
local wakeTimer, wakeDue
local rangeTicker, rangeList
local sentGUID, sentSpell, sentAt, sentSelf
local claimGUID, claimCell
local cells, seen = {}, {}
local events = CreateFrame("Frame")
local Queue, Refresh, Apply

local function SetItem(button, itemID)
    button.itemID, button.weaponSlot = itemID, nil
    button:SetAttribute("type1", itemID and "item" or nil)
    button:SetAttribute("item1", itemID and (ITEM_LINK .. itemID) or nil)
    button:SetAttribute("type2", nil)
    button:SetAttribute("macrotext1", nil)
    button:SetAttribute("macrotext2", nil)
end

local function SetWeapon(button, itemID, slot)
    button.itemID, button.weaponSlot = itemID, slot
    button:SetAttribute("item1", nil)
    button:SetAttribute("type1", "macro")
    button:SetAttribute("type2", "macro")
    button:SetAttribute("macrotext1", WEAPON_MACRO:format(itemID, slot))
    button:SetAttribute("macrotext2", WEAPON_MACRO:format(itemID, slot == MAIN_HAND and OFF_HAND or MAIN_HAND))
end

local function Icon(button)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, HIGHLIGHT_ALPHA)
    local border = Display.Border(button)
    border:SetStyle("Solid")
    border:SetShown(true)
end

local function HideMenu()
    if popup and not InCombatLockdown() then
        popup:Hide()
        popup:ClearAllPoints()
    end
end

local function LeftMenu()
    if popup and popup:IsShown() and not popup:IsMouseOver()
        and not (popup.owner and popup.owner:IsMouseOver()) then HideMenu() end
end

local function LeaveMenu()
    C_Timer.After(LEAVE_DELAY, LeftMenu)
end

local function OnItemEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(self.itemID)
    if self.weaponSlot and S.Get("leftClickMainHand") then GameTooltip:AddLine(TEXT_HANDS, 1, 1, 1) end
    GameTooltip:Show()
end

local function OnItemLeave()
    GameTooltip:Hide()
    LeaveMenu()
end

local function OnItemUsed(_, _, down)
    if not down then HideMenu() end
end

local function MenuButton(i)
    local button = popup.buttons[i]
    if button then return button end
    button = CreateFrame("Button", nil, popup, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyUp", "AnyDown")
    Icon(button)
    button:SetScript("PostClick", OnItemUsed)
    button:SetScript("OnEnter", OnItemEnter)
    button:SetScript("OnLeave", OnItemLeave)
    popup.buttons[i] = button
    return button
end

local function BuildMenu()
    popup = CreateFrame("Frame", nil, UIParent)
    popup:SetFrameStrata("DIALOG")
    popup:SetClampedToScreen(true)
    popup:EnableMouse(true)
    popup:SetScript("OnLeave", LeaveMenu)
    local back = popup:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.031, 0.035, 0.047, 0.95)
    Display.FrameBorder(popup)
    popup.buttons = {}
end

local function FillMenu(items, slot)
    local count = 0
    wipe(seen)
    for _, id in ipairs(items) do
        if not seen[id] and C_Item.GetItemCount(id) > 0 then
            seen[id] = true
            count = count + 1
            local button = MenuButton(count)
            if slot then SetWeapon(button, id, slot) else SetItem(button, id) end
            button.icon:SetTexture(R.ItemIcon(id))
            button:SetSize(MENU_CELL, MENU_CELL)
            button:ClearAllPoints()
            local row, col = math.floor((count - 1) / MENU_COLS), (count - 1) % MENU_COLS
            button:SetPoint("TOPLEFT", MENU_PAD + col * (MENU_CELL + GAP), -MENU_PAD - row * (MENU_CELL + GAP))
            button:Show()
        end
    end
    for i = count + 1, #popup.buttons do popup.buttons[i]:Hide() end
    local cols, rows = math.max(1, math.min(count, MENU_COLS)), math.max(1, math.ceil(count / MENU_COLS))
    popup:SetSize(cols * (MENU_CELL + GAP) - GAP + MENU_PAD * 2, rows * (MENU_CELL + GAP) - GAP + MENU_PAD * 2)
    return count
end

local function OpenMenu(cell)
    if Display.IsUnlocked() or InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() or not cell.items then return end
    if not popup then BuildMenu() end
    popup.owner = cell
    local count = FillMenu(cell.items, cell.slot)
    popup:ClearAllPoints()
    if (cell:GetBottom() or 0) * cell:GetEffectiveScale() / popup:GetEffectiveScale() < popup:GetHeight() + MENU_GAP then
        popup:SetPoint("BOTTOM", cell, "TOP", 0, MENU_GAP)
    else
        popup:SetPoint("TOP", cell, "BOTTOM", 0, -MENU_GAP)
    end
    popup:SetShown(count > 0)
end

local function OnCellHide(cell)
    if popup and popup.owner == cell then HideMenu() end
end

local function OnCellEnter(cell)
    OpenMenu(cell)
end

local function OnCellLeave()
    LeaveMenu()
end

local function OnCellUsed(cell, button, down)
    if button == "LeftButton" then
        if sentGUID and sentAt == GetTime() and sentSpell == cell.spell and not cell.items then
            claimGUID, claimCell = sentGUID, cell
        end
        return
    end
    if button ~= "MiddleButton" or down or not cell.key then return end
    R.Hide(cell.key)
    Queue()
end

local function GetCell(i)
    local cell = cells[i]
    if cell then return cell end
    cell = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate")
    cell:RegisterForClicks("AnyUp", "AnyDown")
    Icon(cell)
    cell.count = cell:CreateFontString(nil, "OVERLAY")
    cell.count:SetPoint("BOTTOMRIGHT", -COUNT_INSET, COUNT_INSET)
    cell:SetScript("PostClick", OnCellUsed)
    cell:SetScript("OnEnter", OnCellEnter)
    cell:SetScript("OnLeave", OnCellLeave)
    cell:SetScript("OnHide", OnCellHide)
    cell.timer = CreateFrame("Cooldown", nil, cell, "CooldownFrameTemplate")
    cell.timer:SetAllPoints()
    cell.timer:SetDrawEdge(false)
    cell.timer:SetReverse(true)
    cells[i] = cell
    return cell
end

local function ShowTimer(cell, aura)
    if aura and Left(aura) and not Secret(aura.duration) then
        cell.timer:SetCooldown(aura.expirationTime - aura.duration, aura.duration)
        cell.timer:Show()
    else
        cell.timer:Hide()
    end
end

local function StopRange()
    if rangeTicker then rangeTicker:Cancel() end
    rangeTicker, rangeList = nil, nil
end

local function Hides(entry, inRange)
    return S.Get("raidBuffRangeHide") and inRange == 0 and entry.rangeSpell ~= nil or false
end

local function PaintRange(cell, entry, inRange)
    local missing = entry.rangeUnits and #entry.rangeUnits
    cell.icon:SetAlpha(missing and inRange == 0 and RANGE_DIM or 1)
    if missing then cell.count:SetFormattedText(RANGE_COUNT, inRange, missing) end
end

local function OnRangeTick()
    if not R.On() or not S.Get("raidBuffRange") or not frame:IsShown() then return StopRange() end
    if InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() then return end
    for _, entry in ipairs(rangeList) do
        if entry.rangeUnits then
            local inRange = R.InRange(entry)
            if Hides(entry, inRange) ~= not entry.cell then return Queue() end
            if entry.cell then PaintRange(entry.cell, entry, inRange) end
        end
    end
end

local function RangeMoves(entry)
    if not (entry.rangeUnits and entry.rangeSpell) then return false end
    for _, unit in ipairs(entry.rangeUnits) do
        if not UnitIsUnit(unit, "player") then return true end
    end
    return false
end

local function SetAction(cell, entry)
    local slot = entry.slot and S.Get("leftClickMainHand") and MAIN_HAND or entry.slot
    if entry.item and slot then SetWeapon(cell, entry.item, slot) else SetItem(cell, entry.item) end
    cell.slot, cell.unit = slot, entry.unit
    cell:SetAttribute("spell1", entry.spell)
    cell:SetAttribute("unit1", entry.unit)
    if entry.spell then cell:SetAttribute("type1", "spell") elseif not entry.item then cell:SetAttribute("type1", nil) end
end

local function Show(list)
    claimGUID, claimCell = nil, nil
    local size = S.Get("iconSize")
    local moving, shown = false, 0
    for _, entry in ipairs(list) do
        local inRange = entry.rangeUnits and R.InRange(entry)
        if not Hides(entry, inRange) then
            shown = shown + 1
            local cell = GetCell(shown)
            cell:SetSize(size, size)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", (shown - 1) * (size + GAP), 0)
            cell.icon:SetTexture(entry.icon)
            cell.count:SetFont(RT.Media.Font(), COUNT_SIZE, "OUTLINE")
            cell.count:SetText(entry.count or "")
            cell.items, cell.key = entry.items, entry.key
            cell.spell, cell.single, cell.solo = entry.spell, entry.single, entry.solo
            SetAction(cell, entry)
            ShowTimer(cell, entry.aura)
            cell:SetAlpha(1)
            cell:Show()
            PaintRange(cell, entry, inRange)
            entry.cell = cell
        end
        if RangeMoves(entry) then moving = true end
    end
    for i = shown + 1, #cells do cells[i]:Hide() end
    frame:SetSize(math.max(shown, 1) * (size + GAP) - GAP, size)
    if moving then
        rangeList = list
        rangeTicker = C_Timer.NewTicker(RANGE_INTERVAL, OnRangeTick)
    end
    local owner = popup and popup:IsShown() and popup.owner
    if not owner then return end
    if owner:IsShown() and owner.items then OpenMenu(owner) else HideMenu() end
end

local function PreviewList()
    local list = {}
    for _, p in ipairs(PREVIEW) do
        local spell = p.raid and R.RaidSample() or p.spell
        if p.item or spell then
            list[#list + 1] = { icon = p.item and C_Item.GetItemIconByID(p.item) or C_Spell.GetSpellTexture(spell),
                count = p.raid and S.Get("raidBuffRange") and ("1/" .. p.count) or p.count }
        end
    end
    return list
end

local function StopWake()
    if wakeTimer then wakeTimer:Cancel() end
    wakeTimer, wakeDue = nil, nil
end

local function OnWake()
    wakeTimer, wakeDue = nil, nil
    Refresh()
end

local function ArmWake(seconds)
    local due = GetTime() + seconds
    if wakeTimer and math.abs(due - wakeDue) < WAKE_SAME then return end
    StopWake()
    wakeDue = due
    wakeTimer = C_Timer.NewTimer(seconds + WAKE_PAD, OnWake)
end

function Refresh()
    pending = nil
    if not frame or InCombatLockdown() then return end
    StopRange()
    if Display.IsUnlocked("Buffs") then return Show(PreviewList()) end
    local list = R.Collect()
    if not list then return end
    Show(list)
    local wakeAt = R.WakeAt()
    if wakeAt then ArmWake(wakeAt) else StopWake() end
end

function Queue()
    if pending then return end
    pending = true
    C_Timer.After(QUEUE_DELAY, Refresh)
end

local function FadeCast(castGUID, spellID)
    local onSelf = castGUID ~= nil and castGUID == sentGUID and sentSelf
    if castGUID ~= nil and castGUID == claimGUID then
        if claimCell:IsShown() and claimCell.single ~= false then claimCell:SetAlpha(0) end
        claimGUID, claimCell = nil, nil
    end
    for _, cell in ipairs(cells) do
        if cell:IsShown() and R.CastCovers(cell.key, spellID, onSelf and cell.solo ~= false) then cell:SetAlpha(0) end
    end
end

local function FadeWeapons()
    for _, cell in ipairs(cells) do
        if cell:IsShown() and R.WeaponCovered(cell.key) then cell:SetAlpha(0) end
    end
end

local function FadeTarget()
    for _, cell in ipairs(cells) do
        if cell:IsShown() and cell.unit == "target" then cell:SetAlpha(0) end
    end
end

local function Sent(target, castGUID, spellID)
    if Secret(castGUID) or Secret(spellID) then
        sentGUID = nil
        return
    end
    sentGUID, sentSpell, sentAt = castGUID, spellID, GetTime()
    sentSelf = not Secret(target) and target == UnitName("player")
end

local function OnEvent(_, event, unit, arg2, arg3, arg4)
    if event == "UNIT_SPELLCAST_SENT" then return Sent(arg2, arg3, arg4) end
    local spellID = arg3
    if event == "PLAYER_ENTERING_WORLD" then
        R.ForgetBags()
        return Apply()
    end
    if event == "PLAYER_REGEN_ENABLED" then return Apply() end
    if event == "UNIT_AURA" then R.AurasChanged(not Secret(unit) and unit or nil) end
    if event == "GROUP_ROSTER_UPDATE" then R.AurasChanged() end
    if event == "UNIT_AURA" and (InCombatLockdown() or Secret(unit)
        or not (GROUP_UNIT[unit] or unit == "target" and R.WatchesTarget())) then return end
    if event == "PLAYER_REGEN_DISABLED" then
        events:UnregisterEvent("UNIT_AURA")
        StopRange()
        HideMenu()
        FadeTarget()
        return
    end
    if event == "BAG_UPDATE_DELAYED" then R.ForgetBags() end
    if event == "ITEM_DATA_LOAD_RESULT" then
        if not R.Requested(unit) then return end
        R.ForgetBags()
    end
    if event == "UNIT_INVENTORY_CHANGED" or event == "WEAPON_ENCHANT_CHANGED" then FadeWeapons() end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if Secret(spellID) then return end
        FadeCast(not Secret(arg2) and arg2 or nil, spellID)
        if not (R.NoteImbueCast(spellID) or R.NoteFoodCast(spellID)) then return end
    end
    Queue()
end

-- Outside raids the row is always empty, so only zoning is watched there.
local function Listen()
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    if not RT.InRaidInstance() then return end
    R.AurasChanged()
    if S.Get("raidBuffs") or R.WatchesTanks() then
        events:RegisterEvent("UNIT_AURA")
        events:RegisterEvent("GROUP_ROSTER_UPDATE")
    elseif R.WatchesTarget() then
        events:RegisterUnitEvent("UNIT_AURA", "player", "target")
    else
        events:RegisterUnitEvent("UNIT_AURA", "player")
    end
    if R.WatchesTarget() then events:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if R.WatchesTanks() then events:RegisterEvent("PLAYER_ROLES_ASSIGNED") end
    if S.Get("personalBuffs") or S.Get("weaponEnhancements") then
        events:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
        events:RegisterEvent("WEAPON_ENCHANT_CHANGED")
    end
    events:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("ITEM_DATA_LOAD_RESULT")
end

-- The row holds secure buttons, so it is only built, moved and shown out of combat.
function Apply()
    if InCombatLockdown() then
        if R.On() or frame and frame:IsShown() then events:RegisterEvent("PLAYER_REGEN_ENABLED") end
        return
    end
    HideMenu()
    events:UnregisterAllEvents()
    StopWake()
    StopRange()
    if not R.On() then
        if frame then frame:Hide() end
        return
    end
    if not frame then frame = CreateFrame("Frame", nil, UIParent) end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", Display.Anchor("Buffs"), "TOPLEFT")
    frame:Show()
    Listen()
    Refresh()
end

events:SetScript("OnEvent", OnEvent)

RT.Listen("SettingsChanged", Apply)
RT.Listen("ProfileChanged", Apply)
RT.Listen("Unlocked", Apply)
RT.OnReady(Apply)
