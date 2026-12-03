-- BuffsPage.lua: the Buffs tab: which missing consumables, raid buffs and class buffs the raid buff row shows.
local _, RT = ...

local UI = RT.UI
local D, R = RT.BuffData, RT.Buffs

local KEY = "Auras/Buffs"
local LEAD = "A row of icons for what you are missing, only inside raids. Click an icon to use or cast it, hover it to pick another item, middle-click to hide it until you reload. Move it with Size and Move. Off while EllesmereUI or Naowh Forever buff reminders are loaded."

local CLASS_ROWS = {
    { "toggle", "personalBuffs", "Remind me of my class buffs" },
    { "toggle", "thornsTankOnly", "Thorns: remind me only for the tanks" },
    { "text", "personalBuffExtra", "Also these spell IDs, separated by commas" },
}
local _, class = UnitClass("player")
for _, family in ipairs(D.PERSONAL) do
    if family.class == class then CLASS_ROWS[#CLASS_ROWS + 1] = { "personal", family } end
end

local RAID_ROWS = {
    { "toggle", "raidBuffs", "Remind me of missing raid buffs" },
    { "toggle", "raidBuffsOwn", "Only buffs I can cast" },
    { "toggle", "raidBuffRange", "Count who is in range" },
    { "toggle", "raidBuffRangeHide", "Hide a buff while nobody missing it is in range" },
    { "toggle", "hideBlessingsOnPaladin", "No blessing reminder on my paladin" },
}
for _, family in ipairs(D.RAID) do RAID_ROWS[#RAID_ROWS + 1] = { "toggle", "raid_" .. family.key, family.name } end

local GROUPS = {
    { title = "BUFFS AND CONSUMABLES", rows = {
        { "toggle", "enabled", "Show the buff row in raids" },
        { "slider", "iconSize", "Icon size", 20, 80, 1 },
        { "slider", "consumablesMinutes", "Remind me this many minutes before one runs out", 0, 15, 1 },
    } },
    { title = "CONSUMABLES", rows = {
        { "toggle", "consumables", "Remind me of consumables" },
        { "toggle", "onlyIfCarried", "Only ones in my bags" },
        { "toggle", "food", "Food" },
        { "toggle", "flask", "Flask" },
        { "toggle", "battle", "Elixirs" },
        { "toggle", "scroll", "Scrolls" },
        { "toggle", "otherBuffs", "Juju, Zanza, stamina drinks and other buffs in my bags" },
        { "toggle", "weaponEnhancements", "Weapon stones and oils" },
        { "toggle", "leftClickMainHand", "Left-click oils and poisons onto my main hand" },
    } },
    { title = "RAID BUFFS", rows = RAID_ROWS },
    { title = "CLASS BUFFS", rows = CLASS_ROWS },
}

function UI.SettingRows.personal(row)
    local family = row[2]
    local spec
    spec = { key = "personal_" .. family.key, label = family.name, toggle = true,
        get = function() return R.PersonalPicked(family) end,
        set = function(on) spec.store.Set(spec.key, on) end }
    return spec
end

UI.DeclareGroups(KEY, RT.SettingsStore("buffs"), GROUPS)
RT.Window.AddPage("buffs", "Buffs", { settings = KEY, lead = LEAD })
