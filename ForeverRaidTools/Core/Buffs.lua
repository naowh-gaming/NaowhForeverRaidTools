-- Buffs.lua: the buff and consumable rules: which food, flask, elixir, scroll, weapon and class buffs are missing in a raid.
local _, RT = ...

local D = RT.BuffData
local S = RT.SettingsStore("buffs")

local MAX_AURAS = 40
local MAX_ELIXIRS = 3
local SECONDS = 60
local PARTY_UNITS, RAID_UNITS_MAX = 4, 40
local CATEGORY_ORDER = { "food", "flask", "scroll", "battle" }
local WEAPON_SLOTS = { 16, 17 }
local IMBUE = Enum.ItemEnchantType.Imbue
local TEMPORARY = Enum.ItemEnchantType.Temporary
local FISHING_POLE = Enum.ItemWeaponSubclass.Fishingpole
local WEAPON_KIND = {}
for _, name in ipairs({ "Axe1H", "Axe2H", "Sword1H", "Sword2H", "Dagger", "Polearm" }) do
    WEAPON_KIND[Enum.ItemWeaponSubclass[name]] = "sharp"
end
for _, name in ipairs({ "Mace1H", "Mace2H", "Staff", "Unarmed" }) do
    WEAPON_KIND[Enum.ItemWeaponSubclass[name]] = "blunt"
end
local WEAPON_FITS = { sharp = {}, blunt = {} }
for _, id in ipairs(D.WEAPON_ITEMS) do
    local kind = D.WEAPON_ITEM_KIND[id]
    for fit, items in pairs(WEAPON_FITS) do
        if not kind or kind == fit then items[#items + 1] = id end
    end
end
local REQUIRED_LEVEL = 5
local ITEM_ICON = 10
local ELITE = { elite = true, rareelite = true, worldboss = true }
local NOT_WITH = { "EllesmereUIAuraBuffReminders", "NaowhForever_Combat" }

local GROUP_UNIT = { player = true }
local RAID_UNITS, PARTY_UNITS_LIST = {}, {}
for i = 1, PARTY_UNITS do
    GROUP_UNIT["party" .. i] = true
    PARTY_UNITS_LIST[i] = "party" .. i
end
for i = 1, RAID_UNITS_MAX do
    GROUP_UNIT["raid" .. i] = true
    RAID_UNITS[i] = "raid" .. i
end

local BUILT_IN = {}
for category, group in pairs(D.DEFAULT_GROUPS) do
    for _, id in ipairs(group.items) do BUILT_IN[id] = category end
end

local buffPool, members, memberCount, classes = {}, {}, 0, {}
local fresh = {}
local missingUnits = {}
local requested = {}
local carried
local wellFedName
local wakeAt
local lastImbue
local hidden = {}
local custom, customText = {}, ""

local function Secret(v)
    return issecretvalue(v)
end

local function Buffs(unit)
    local buffs = buffPool[unit]
    if buffs and fresh[unit] then return buffs end
    if buffs then wipe(buffs) else buffs = {}; buffPool[unit] = buffs end
    for i = 1, MAX_AURAS do
        local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
        if not aura then break end
        if Secret(aura.spellId) then return nil end
        buffs[aura.spellId] = aura
    end
    fresh[unit] = true
    return buffs
end

local function Seen(unit)
    if UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit) and UnitIsVisible(unit) then return true end
    fresh[unit] = nil
    return false
end

local function Find(buffs, ids, own)
    for _, id in ipairs(ids) do
        local aura = buffs[id]
        if aura and (not own or Secret(aura.sourceUnit) or aura.sourceUnit == "player") then return aura end
    end
end

local function Named(buffs, name)
    if not name then return nil end
    for _, aura in pairs(buffs) do
        if aura.name == name then return aura end
    end
end

local function WellFed(buffs)
    wellFedName = wellFedName or C_Spell.GetSpellName(D.WELL_FED[1])
    for _, aura in pairs(buffs) do
        if aura.name == wellFedName then return aura end
    end
end

local function ItemIcon(itemID)
    if D.WEAPON_ICONS[itemID] then return D.WEAPON_ICONS[itemID] end
    local icon = select(ITEM_ICON, C_Item.GetItemInfo(itemID))
    if icon then return icon end
    if not requested[itemID] then
        requested[itemID] = true
        C_Item.RequestLoadItemDataByID(itemID)
    end
    return C_Item.GetItemIconByID(itemID)
end

local function FirstCarried(items)
    for _, id in ipairs(items) do
        if C_Item.GetItemCount(id) > 0 then return id end
    end
end

local function Left(aura)
    local expiry = aura.expirationTime
    if Secret(expiry) or not expiry or expiry == 0 then return nil end
    return expiry - GetTime()
end

local function Wake(seconds)
    if not wakeAt or seconds < wakeAt then wakeAt = seconds end
end

local function FoodItemIcon(spellID)
    for bag = 0, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local id = C_Container.GetContainerItemID(bag, slot)
            if id then
                local _, spell = C_Item.GetItemSpell(id)
                if spell == spellID then return C_Item.GetItemIconByID(id) end
            end
        end
    end
end

local function Consumable(list, buffs, group, item, icon, onlyCarried)
    local aura = Find(buffs, group.auras) or group.wellFed and WellFed(buffs)
    local left = aura and Left(aura)
    local warn = S.Get("consumablesMinutes") * SECONDS
    if aura and not (left and left <= warn) then
        if left then Wake(left - warn) end
        return
    end
    if not item and onlyCarried then return end
    list[#list + 1] = { icon = item and ItemIcon(item) or icon, aura = aura, item = item }
end

local function ScanBags()
    carried = {}
    local best, level = {}, UnitLevel("player")
    for bag = 0, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local id = C_Container.GetContainerItemID(bag, slot)
            local category = id and BUILT_IN[id]
            if id and not category then
                local _, spell = C_Item.GetItemSpell(id)
                category = spell and D.FOOD_SPELLS[spell] and "food"
            end
            local need = category and select(REQUIRED_LEVEL, C_Item.GetItemInfo(id))
            if category and not need and not requested[id] then
                requested[id] = true
                C_Item.RequestLoadItemDataByID(id)
            end
            need = need or 0
            if category and need <= level then
                local items = carried[category]
                if not items then items = {}; carried[category] = items end
                if not best[category] or need > best[category] then
                    table.insert(items, 1, id)
                    best[category] = need
                else
                    items[#items + 1] = id
                end
            end
        end
    end
    return carried
end

local function CarriedBuiltIn(category, builtIn)
    local items = (carried or ScanBags())[category]
    if not items then return end
    return { items = items, auras = builtIn.auras, wellFed = builtIn.wellFed }, items[1]
end

local function Outranked(item, buffs)
    local auras = D.OUTRANKED_BY[item]
    return auras and Find(buffs, auras)
end

local function FamilyGroup(items, buffs, byItem)
    local auras = byItem[items[1]]
    for _, id in ipairs(items) do
        if not (Find(buffs, byItem[id]) or Outranked(id, buffs)) then
            auras = byItem[id]
            break
        end
    end
    local same, best, bestNeed = {}, 1, -1
    for _, id in ipairs(items) do
        if byItem[id] == auras then
            same[#same + 1] = id
            local need = select(REQUIRED_LEVEL, C_Item.GetItemInfo(id)) or 0
            if need > bestNeed then best, bestNeed = #same, need end
        end
    end
    same[1], same[best] = same[best], same[1]
    return { items = same, auras = auras }, same[1]
end

local function Elixirs(list, buffs, carriedItems)
    local seen, shown = {}, 0
    for _, id in ipairs(carriedItems) do
        local auras = D.ELIXIR_AURAS[id]
        if not seen[auras] then
            seen[auras] = true
            local same = {}
            for _, other in ipairs(carriedItems) do
                if D.ELIXIR_AURAS[other] == auras then same[#same + 1] = other end
            end
            local group, item = FamilyGroup(same, buffs, D.ELIXIR_AURAS)
            local before = #list
            if not Outranked(item, buffs) then Consumable(list, buffs, group, item, nil, true) end
            if #list > before then
                list[#list].items, list[#list].key = group.items, "battle"
                shown = shown + 1
                if shown == MAX_ELIXIRS then return end
            end
        end
    end
end

local function ConsumableKind(list, buffs, category)
    local onlyCarried = S.Get("onlyIfCarried")
    local builtIn = D.DEFAULT_GROUPS[category]
    local group, item
    if onlyCarried or builtIn.carried then
        group, item = CarriedBuiltIn(category, builtIn)
        if item and category == "scroll" then
            group, item = FamilyGroup(group.items, buffs, D.SCROLL_AURAS)
            if Outranked(item, buffs) then group = nil end
        elseif item and category == "battle" then
            Elixirs(list, buffs, group.items)
            group = nil
        end
    elseif category == "food" then
        group, item = CarriedBuiltIn(category, builtIn)
        group = group or builtIn
    else
        group, item = builtIn, FirstCarried(builtIn.items)
    end
    if group then
        local before = #list
        local icon = group.items[1] and ItemIcon(group.items[1])
        if category == "food" then
            icon = RT.DB().lastFoodIcon or icon or C_Spell.GetSpellTexture(D.WELL_FED[1])
        end
        Consumable(list, buffs, group, item, icon, onlyCarried)
        if #list > before then list[#list].items, list[#list].key = group.items, category end
    end
end

local function Consumables(list, buffs)
    for _, category in ipairs(CATEGORY_ORDER) do
        if S.Get(category) then ConsumableKind(list, buffs, category) end
    end
end

local function OtherBuffs(list, buffs)
    local items = (carried or ScanBags()).other
    if not items then return end
    local group, item = FamilyGroup(items, buffs, D.OTHER_AURAS)
    local before = #list
    Consumable(list, buffs, group, item, nil, true)
    if #list > before then list[#list].items, list[#list].key = group.items, "other" end
end

local function Picked(family)
    return S.Get("raid_" .. family.key)
end

local function HideBlessings()
    return S.Get("hideBlessingsOnPaladin") and select(2, UnitClass("player")) == "PALADIN"
        and GetNumGroupMembers() > 0
end

local function Knows(spells)
    for _, id in ipairs(spells) do
        if C_SpellBook.IsSpellKnown(id) then return id end
    end
end

local function AddMember(unit, playerBuffs)
    local _, class = UnitClass(unit)
    if not class or Secret(class) then return end
    classes[class] = true
    if not Seen(unit) then return end
    local buffs = UnitIsUnit(unit, "player") and playerBuffs or Buffs(unit)
    if not buffs then return end
    memberCount = memberCount + 1
    local member = members[memberCount]
    if not member then member = {}; members[memberCount] = member end
    member.class, member.buffs, member.unit = class, buffs, unit
end

local function AddGroup(playerBuffs)
    memberCount = 0
    wipe(classes)
    local n = GetNumGroupMembers()
    if IsInRaid() then
        for i = 1, n do AddMember(RAID_UNITS[i] or ("raid" .. i), playerBuffs) end
    else
        AddMember("player", playerBuffs)
        for i = 1, n - 1 do AddMember(PARTY_UNITS_LIST[i] or ("party" .. i), playerBuffs) end
    end
end

local function IsTank(unit)
    local role = UnitGroupRolesAssigned(unit)
    if not Secret(role) and role == "TANK" then return true end
    return GetPartyAssignment("MAINTANK", unit) and true or false
end

local function Missing(family, units)
    local missing, first = 0, nil
    if units then wipe(units) end
    for m = 1, memberCount do
        local member = members[m]
        if not (family.skip and family.skip[member.class]) and not (family.skipTanks and IsTank(member.unit))
            and not Find(member.buffs, family.spells) then
            missing = missing + 1
            first = first or member.unit
            if units then units[missing] = member.unit end
        end
    end
    return missing, first
end

local function RaidBuffs(list, playerBuffs)
    AddGroup(playerBuffs)
    local own = S.Get("raidBuffsOwn")
    local hideBlessings = HideBlessings()
    for _, family in ipairs(D.RAID) do
        local picked = Picked(family) and not (hideBlessings and family.class == "PALADIN")
        local spell = picked and Knows(family.spells)
        if picked and (spell or not (own or family.talent) and classes[family.class]) then
            local units
            if S.Get("raidBuffRange") then
                units = missingUnits[family.key]
                if not units then units = {}; missingUnits[family.key] = units end
            end
            local missing, first = Missing(family, units)
            if missing > 0 then
                list[#list + 1] = { icon = C_Spell.GetSpellTexture(family.spells[1]), key = family,
                    spell = spell or nil, unit = spell and first or nil, count = memberCount > 1 and missing,
                    single = missing == 1, solo = memberCount == 1, rangeUnits = units, rangeSpell = units and spell }
            end
        end
    end
    for m = 1, memberCount do members[m].buffs = nil end
end

local function PersonalPicked(family)
    local on = S.Get("personal_" .. family.key)
    if on == nil then return not family.off end
    return on
end

local function PersonalWarn()
    return S.Get("consumablesMinutes") * SECONDS
end

local function Lasts(left, warn, duration)
    if not left or left <= 0 then return true end
    if duration and duration <= warn then warn = 0 end
    if left <= warn then return false end
    Wake(left - warn)
    return true
end

local function SlotEnchanted(weaponSlot, warn, kind)
    for _, enchant in pairs(C_Item.GetWeaponEnchantInfo(weaponSlot)) do
        if enchant.hasEnchant and enchant.enchantType == kind and Lasts(enchant.timeLeft / 1000, warn) then return true end
    end
    return false
end

local function Armed(slot)
    local id = GetInventoryItemID("player", slot)
    if not id then return false end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(id)
    return class == Enum.ItemClass.Weapon and subclass ~= FISHING_POLE
end

local function MissingSlot(slots, warn, kind)
    for _, slot in ipairs(slots) do
        if Armed(slot) and not SlotEnchanted(slot == 16 and 0 or 1, warn, kind) then
            return slot
        end
    end
end

local function WeaponEnhancement(list)
    local warn, onlyCarried = S.Get("consumablesMinutes") * SECONDS, S.Get("onlyIfCarried")
    for _, slot in ipairs(WEAPON_SLOTS) do
        if Armed(slot) and not SlotEnchanted(slot == 16 and 0 or 1, warn, TEMPORARY) then
            local _, _, _, _, _, _, subclass = C_Item.GetItemInfoInstant(GetInventoryItemID("player", slot))
            local kind = WEAPON_KIND[subclass]
            local items = WEAPON_FITS[kind] or D.WEAPON_ITEMS
            local item = FirstCarried(items)
            if item or not onlyCarried then
                local icon = D.WEAPON_ICONS[kind == "blunt" and D.WEAPON_ICON_BLUNT or D.WEAPON_ICON_ITEM]
                list[#list + 1] = { icon = item and ItemIcon(item) or icon, items = items, item = item, slot = slot,
                    key = "weapon" }
                return
            end
        end
    end
end

local function TargetHas(spells)
    for i = 1, MAX_AURAS do
        local aura = C_UnitAuras.GetAuraDataByIndex("target", i, "HARMFUL")
        if not aura or Secret(aura.spellId) then return aura ~= nil end
        for _, id in ipairs(spells) do
            if aura.spellId == id then return true end
        end
    end
end

local function EliteTarget()
    if not UnitExists("target") or UnitIsDeadOrGhost("target") or not UnitCanAttack("player", "target") then
        return false
    end
    local kind = UnitClassification("target")
    return not Secret(kind) and ELITE[kind] or false
end

local function Has(family, buffs, warn)
    if family.weapons then return MissingSlot(family.weapons, warn, IMBUE) == nil end
    if family.target then return not EliteTarget() or TargetHas(family.spells) end
    local aura = Find(buffs, family.auras or family.spells, family.own)
        or family.custom and Named(buffs, C_Spell.GetSpellName(family.spells[1]))
    local duration = aura and not Secret(aura.duration) and aura.duration or nil
    return aura and Lasts(Left(aura), warn, duration), aura
end

local function TankOnly(family)
    return family.key == "thorns" and S.Get("thornsTankOnly")
end

local function GroupUnit(i)
    if IsInRaid() then return RAID_UNITS[i] end
    if i == 1 then return "player" end
    return PARTY_UNITS_LIST[i - 1]
end

local function OnTanks(list, family, buffs, warn, spell)
    local missing, first, firstAura = 0, nil, nil
    for i = 1, GetNumGroupMembers() do
        local unit = GroupUnit(i)
        if IsTank(unit) then
            local tankBuffs = Seen(unit) and (UnitIsUnit(unit, "player") and buffs or Buffs(unit))
            if tankBuffs then
                local has, aura = Has(family, tankBuffs, warn)
                if not has then
                    missing = missing + 1
                    if not first then first, firstAura = unit, aura end
                end
            end
        end
    end
    if missing > 0 then
        list[#list + 1] = { icon = C_Spell.GetSpellTexture(spell), aura = firstAura, key = family, spell = spell,
            unit = first, count = missing > 1 and missing, single = missing == 1,
            solo = missing == 1 and UnitIsUnit(first, "player") }
    end
end

local function CustomBuffs()
    local text = S.Get("personalBuffExtra")
    if text == customText then return custom end
    customText, custom = text, {}
    local seen = {}
    for id in tostring(text or ""):gmatch("%d+") do
        id = tonumber(id)
        if not seen[id] then
            seen[id] = true
            custom[#custom + 1] = { spells = { id }, custom = true }
        end
    end
    return custom
end

local function PersonalBuffs(list, buffs)
    if UnitIsDeadOrGhost("player") then return end
    local _, class = UnitClass("player")
    local warn = PersonalWarn()
    for _, family in ipairs(D.PERSONAL) do
        local spell = family.class == class and PersonalPicked(family) and Knows(family.spells)
        if spell and family.tankTalent and not (C_SpellBook.IsSpellKnown(family.tankTalent) or IsTank("player")) then
            spell = nil
        end
        if spell and TankOnly(family) and GetNumGroupMembers() > 0 then
            OnTanks(list, family, buffs, warn, spell)
            spell = nil
        end
        if spell then
            if family.key == "imbue" and lastImbue and C_SpellBook.IsSpellKnown(lastImbue) then
                spell = lastImbue
            end
            local has, aura = Has(family, buffs, warn)
            if not has then
                local entry = { icon = C_Spell.GetSpellTexture(spell), aura = aura, key = family }
                if family.items then
                    entry.items, entry.item = family.items, FirstCarried(family.items)
                    entry.slot = MissingSlot(family.weapons, warn, IMBUE)
                    if family.conjure and not entry.item then entry.spell, entry.unit = spell, "player" end
                else
                    entry.spell, entry.unit = spell, family.target and "target" or "player"
                end
                list[#list + 1] = entry
            end
        end
    end
    for _, family in ipairs(CustomBuffs()) do
        local spell = Knows(family.spells)
        if spell then
            local has, aura = Has(family, buffs, warn)
            if not has then
                list[#list + 1] = { icon = C_Spell.GetSpellTexture(spell), aura = aura, key = family,
                    spell = spell, unit = "player" }
            end
        end
    end
end

local Reminders = {}
RT.Buffs = Reminders

Reminders.GROUP_UNIT = GROUP_UNIT
Reminders.Left = Left
Reminders.Secret = Secret
Reminders.ItemIcon = ItemIcon
Reminders.PersonalPicked = PersonalPicked

-- Players running EllesmereUI's or Naowh Forever's buff reminders already have this row.
function Reminders.Elsewhere()
    for _, name in ipairs(NOT_WITH) do
        if C_AddOns.IsAddOnLoaded(name) then return name end
    end
end

function Reminders.On()
    return S.Get("enabled") and not Reminders.Elsewhere()
end

function Reminders.InRange(entry)
    local count = 0
    if not entry.rangeSpell or InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() then return count end
    for _, unit in ipairs(entry.rangeUnits) do
        if UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit) and UnitIsVisible(unit) then
            if UnitIsUnit(unit, "player") then
                count = count + 1
            else
                local inRange = C_Spell.IsSpellInRange(entry.rangeSpell, unit)
                if not Secret(inRange) and inRange == true then count = count + 1 end
            end
        end
    end
    return count
end

function Reminders.ForgetBags()
    carried = nil
end

function Reminders.WatchesTarget()
    if not S.Get("personalBuffs") then return false end
    local _, class = UnitClass("player")
    for _, family in ipairs(D.PERSONAL) do
        if family.target and family.class == class and PersonalPicked(family) then return true end
    end
    return false
end

function Reminders.WatchesTanks()
    if not S.Get("personalBuffs") then return false end
    local _, class = UnitClass("player")
    for _, family in ipairs(D.PERSONAL) do
        if (TankOnly(family) or family.tankTalent) and family.class == class and PersonalPicked(family) then return true end
    end
    return false
end

local function Casts(family, spellID)
    for _, id in ipairs(family.spells) do
        if id == spellID then return true end
    end
    return false
end

function Reminders.CastCovers(key, spellID, onSelf)
    for _, family in ipairs(D.PERSONAL) do
        if family == key then
            return not family.weapons and (onSelf or not family.others) and Casts(family, spellID)
        end
    end
    for _, family in ipairs(custom) do
        if family == key then return Casts(family, spellID) end
    end
    for _, family in ipairs(D.RAID) do
        if family == key then return onSelf == true and Casts(family, spellID) end
    end
    return false
end

function Reminders.WeaponCovered(key)
    if key == "weapon" then return MissingSlot(WEAPON_SLOTS, S.Get("consumablesMinutes") * SECONDS, TEMPORARY) == nil end
    return type(key) == "table" and key.weapons ~= nil and MissingSlot(key.weapons, PersonalWarn(), IMBUE) == nil
end

function Reminders.NoteImbueCast(spellID)
    for _, family in ipairs(D.PERSONAL) do
        if family.key == "imbue" then
            for _, id in ipairs(family.spells) do
                if id == spellID then
                    lastImbue = spellID
                    return true
                end
            end
            return false
        end
    end
    return false
end

function Reminders.NoteFoodCast(spellID)
    if not D.FOOD_SPELLS[spellID] then return false end
    local icon = FoodItemIcon(spellID) or C_Spell.GetSpellTexture(spellID)
    local db = RT.DB()
    if not icon or db.lastFoodIcon == icon then return false end
    db.lastFoodIcon = icon
    return true
end

function Reminders.RaidSample()
    if not S.Get("raidBuffs") then return nil end
    for _, family in ipairs(D.RAID) do
        if Picked(family) and Knows(family.spells) then return family.spells[1] end
    end
    return D.RAID[2].spells[1]
end

function Reminders.AurasChanged(unit)
    if unit then fresh[unit] = nil else wipe(fresh) end
end

function Reminders.Requested(itemID)
    return requested[itemID] == true
end

function Reminders.WakeAt()
    return wakeAt
end

function Reminders.Hide(key)
    hidden[key] = true
end

function Reminders.Collect()
    if InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() or not RT.InRaidInstance() then return {} end
    local buffs = Buffs("player")
    if not buffs then return nil end
    local list = {}
    wakeAt = nil
    if S.Get("consumables") then
        Consumables(list, buffs)
        if S.Get("otherBuffs") then OtherBuffs(list, buffs) end
        if S.Get("weaponEnhancements") then WeaponEnhancement(list) end
    end
    if S.Get("personalBuffs") then PersonalBuffs(list, buffs) end
    if S.Get("raidBuffs") then RaidBuffs(list, buffs) end
    for i = #list, 1, -1 do
        if hidden[list[i].key] then table.remove(list, i) end
    end
    return list
end
