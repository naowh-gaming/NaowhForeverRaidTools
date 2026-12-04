-- Host.lua: saved data, profiles, chat output and the helpers every other file shares; everything starts at login.
local _, RT = ...

local DB_VERSION = 1
local CHAT_TAG = "|cffffc83dNF Raid Tools|r "
local DEFAULT_PROFILE = "Default"

RT.NAME, RT.VERSION = "ForeverRaidTools", "0.1.0"
RT.MEDIA = { font = "Interface\\AddOns\\ForeverRaidTools\\Media\\Naowh.ttf",
    texture = "Interface\\AddOns\\ForeverRaidTools\\Media\\NaowhGradient.tga",
    ring = "Interface\\AddOns\\ForeverRaidTools\\Media\\circle_ring.tga",
    disc = "Interface\\AddOns\\ForeverRaidTools\\Media\\circle_mask.tga",
    pixels = "Interface\\AddOns\\ForeverRaidTools\\Media\\Borders\\pixels.tga",
    pixelsTextured = "Interface\\AddOns\\ForeverRaidTools\\Media\\Borders\\pixels-textured.tga",
    logo = "Interface\\AddOns\\ForeverRaidTools\\Media\\NaowhLogo.tga" }

local DEFAULTS = {
    ttsEnabled = true,
    ttsVolume = 100,
    ttsRate = 0,
    countVoice = "Naowh",
    spellDisplay = "Icon",
    spellDuration = 10,
    spellTTS = true,
    spellTTSTimer = 5,
    spellCountdown = 0,
    showSpellName = true,
    textDuration = 10,
    textTTS = true,
    textTTSTimer = 5,
    textCountdown = 0,
    useShared = true,
    usePersonal = true,
    shareOnReadyCheck = false,
    ignoreEveryone = false,
    showAll = false,
}
local NESTED = {
    anchors = {
        Text = { x = 0, y = 180 },
        Icon = { x = 0, y = 40 },
        Bar = { x = -360, y = -120 },
        Notice = { x = 0, y = -60 },
        Interrupt = { x = -220, y = 60 },
        Break = { x = 0, y = 300 },
        Circle = { x = 220, y = 60 },
        BossBar = { x = 420, y = -40 },
        BossEmph = { x = 0, y = -150 },
        Note = { x = -560, y = 120 },
        Markers = { x = -160, y = 340 },
        Buffs = { x = -100, y = 240 },
    },
    tools = {
        inviteWhisper = false, inviteWords = "inv, invite", inviteGuildOnly = false, inviteRank = 1, acceptGuild = false,
        promote = false, promoteNames = "", promoteOfficers = false, officerRank = 1,
        breakShow = true, breakSound = true, breakPrint = false, breakAnnounce = true, breakWidth = 300, breakHeight = 24,
        breakFont = "Naowh", breakTexture = "Naowh", breakBorder = false, breakBorderStyle = "Solid", breakSlug = false,
        autoRepair = false, lootReminder = true, combatLog = false, pullSeconds = 10, pullCount = 5,
        blockEmotes = false, blockTalkingHead = false,
    },
    interrupt = {
        enabled = true, unit = "Target", speak = true, showName = true, font = "Naowh", texture = "Naowh",
        width = 54, height = 54, numberSize = 32, nameSize = 16, spacing = 8, border = false, borderStyle = "Solid", slug = false,
        now = { r = 0.184, g = 0.824, b = 0.478 },
        next = { r = 1, g = 0.784, b = 0.239 },
        idle = { r = 0.149, g = 0.165, b = 0.208 },
    },
    notice = {
        size = 18, font = "Naowh", slug = false, colour = { r = 0.961, g = 0.965, b = 0.973 },
        back = "None", backColour = { r = 0.031, g = 0.035, b = 0.047 }, border = false, borderStyle = "Solid",
    },
    noteView = {
        enabled = true, size = 14, spacing = 3, font = "Naowh", slug = false, colour = { r = 0.961, g = 0.965, b = 0.973 },
        back = "None", backColour = { r = 0.031, g = 0.035, b = 0.047 }, border = false, borderStyle = "Solid",
    },
    markers = {
        enabled = false, visibility = "In a raid", size = 26, spacing = 4, utility = true,
        back = "Naowh", backColour = { r = 0.031, g = 0.035, b = 0.047 }, border = true, borderStyle = "Pixels Textured",
    },
    buffs = {
        enabled = true, iconSize = 40, consumablesMinutes = 2, onlyIfCarried = true,
        consumables = true, food = true, flask = true, scroll = true, battle = true, otherBuffs = false, weaponEnhancements = true,
        raidBuffs = true, raidBuffsOwn = true, raidBuffRange = false, raidBuffRangeHide = false, hideBlessingsOnPaladin = false,
        raid_intellect = true, raid_stamina = true, raid_spirit = true, raid_wild = true, raid_blessing = false,
        personalBuffs = true, personalBuffExtra = "", thornsTankOnly = false, leftClickMainHand = false,
    },
    auraGlows = { enabled = true },
    auraTracking = { enabled = true, raidOnly = true },
    auraSounds = { enabled = true, raidOnly = true, channel = "Master" },
    general = { minimap = true, minimapAngle = 215, scale = "100%" },
    raidList = { open = "When I join a raid group", day = "Every day", hour = 19, minute = 30, scale = 100, x = 300, y = 0 },
    assignments = { onPull = true },
    nicknames = { enabled = true, share = "Both", accept = "Both", raidFrames = false },
    ready = {
        enabled = true, missing = true, itemLevel = 0, enchants = false, repair = true, repairBelow = 40,
        group = true, assignments = true, seconds = 15,
    },
    text = {
        grow = "Down", size = 34, spacing = 4, font = "Naowh", slug = false, colour = { r = 1, g = 0.784, b = 0.239 },
        back = "None", backColour = { r = 0.031, g = 0.035, b = 0.047 }, border = false, borderStyle = "Solid",
    },
    bar = {
        grow = "Down", width = 320, height = 34, spacing = 6, size = 16, font = "Naowh", slug = false, texture = "Naowh", border = false, borderStyle = "Solid",
        fill = { r = 0, g = 0.569, b = 0.929 },
        ink = { r = 0.961, g = 0.965, b = 0.973 },
    },
    circle = {
        shape = "Ring", size = 72, textSize = 13, timerSize = 22, showTimer = true, showBack = true,
        font = "Naowh", slug = false, colour = { r = 0, g = 0.569, b = 0.929 }, ink = { r = 0.961, g = 0.965, b = 0.973 },
    },
    bossBar = {
        enabled = true, hideBlizzard = true, grow = "Up", width = 260, height = 22, spacing = 2, size = 12,
        font = "Naowh", slug = false, texture = "Naowh", icon = true, border = true, borderStyle = "Solid",
        fill = { r = 0, g = 0.569, b = 0.929 }, ink = { r = 0.961, g = 0.965, b = 0.973 },
        back = { r = 0.031, g = 0.035, b = 0.047 }, fillUp = false, limit = 8,
        outline = "Thin", mono = false, showName = true, nameAlign = "Left", showTime = true, timeAlign = "Right", decimals = 3,
        iconSide = "Left", zoom = 8, iconGap = 0, roleIcons = true, dangerIcons = true,
    },
    bossEmph = {
        enabled = true, at = 10, move = true, grow = "Down", width = 320, height = 32, spacing = 4, size = 16,
        font = "Naowh", slug = false, texture = "Naowh", icon = true, border = true, borderStyle = "Solid",
        fill = { r = 1, g = 0.294, b = 0.294 }, ink = { r = 0.961, g = 0.965, b = 0.973 },
    },
    icon = {
        grow = "Right", width = 56, height = 56, spacing = 6, size = 13, timerSize = 18, showTimer = true, showSwipe = true,
        timerAt = "Center", timerX = 0, timerY = 0,
        font = "Naowh", slug = false, ink = { r = 0.961, g = 0.965, b = 0.973 }, border = true, borderStyle = "Solid",
    },
}

RT.WINDOW_SCALES = { "80%", "90%", "100%", "110%", "120%", "140%" }

local ready, waiting = false, {}
local listeners = {}
local db, profile, char

local schema = {}
for key, value in pairs(DEFAULTS) do schema[key] = value end
for key, value in pairs(NESTED) do schema[key] = value end

function RT.Schema()
    return schema
end

function RT.OnReady(fn)
    if ready then fn() else waiting[#waiting + 1] = fn end
end

function RT.Listen(name, fn)
    listeners[name] = listeners[name] or {}
    table.insert(listeners[name], fn)
end

function RT.Fire(name, ...)
    local list = listeners[name]
    if not list then return end
    for i = 1, #list do list[i](...) end
end

function RT.Print(msg)
    print(CHAT_TAG .. msg)
end

function RT.DB()
    return db
end

function RT.Settings()
    return profile
end

function RT.Char()
    return char
end

local stores = {}

local function NewStore(name)
    local defaults = name and NESTED[name] or DEFAULTS
    local S = { listeners = {} }
    local function Values() return name and profile[name] or profile end
    function S.Get(key) return Values()[key] end
    function S.Raw(key) return rawget(Values(), key) end
    function S.Default(key) return defaults[key] end
    function S.Set(key, value)
        Values()[key] = value
        RT.Fire("SettingsChanged")
    end
    function S.OnChange(fn) S.listeners[#S.listeners + 1] = fn end
    return S
end

function RT.SettingsStore(name)
    local key = name or ""
    stores[key] = stores[key] or NewStore(name)
    return stores[key]
end

local function StoresChanged()
    for _, store in pairs(stores) do
        for i = 1, #store.listeners do store.listeners[i]() end
    end
end

RT.Listen("SettingsChanged", StoresChanged)
RT.Listen("ProfileChanged", StoresChanged)

local function BareName(name)
    return (name:gsub("%-.*$", "")):lower()
end

RT.BareName = BareName

function RT.Roster()
    local roster = {}
    for i = 1, GetNumGroupMembers() do
        local full = GetUnitName("raid" .. i, true)
        local _, rank, subgroup = GetRaidRosterInfo(i)
        if full and not (issecretvalue and issecretvalue(full)) then
            full = BareName(full)
            roster[#roster + 1] = { name = full, first = full:match("^%S+"), rank = rank, subgroup = subgroup, index = i }
        end
    end
    return roster
end

function RT.InRaidInstance()
    local _, instanceType = GetInstanceInfo()
    return instanceType == "raid"
end

function RT.CanLead()
    return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
end

local function Seed(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            Seed(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

local function UseProfile(name)
    db.profiles[name] = db.profiles[name] or {}
    profile = setmetatable(db.profiles[name], { __index = DEFAULTS })
    Seed(profile, NESTED)
    char.profile = name
end

function RT.SetProfile(name)
    UseProfile(name)
    RT.Fire("ProfileChanged")
end

local function Boot()
    ForeverRaidToolsDB = ForeverRaidToolsDB or {}
    db = ForeverRaidToolsDB
    db.version = db.version or DB_VERSION
    db.profiles = db.profiles or {}
    db.chars = db.chars or {}
    db.shared = db.shared or {}
    db.personal = db.personal or {}
    db.alerts = db.alerts or {}
    db.bossAbilities = db.bossAbilities or {}
    db.auraGlows = db.auraGlows or {}
    db.auraDisplays = db.auraDisplays or {}
    db.auraSounds = db.auraSounds or {}
    db.moveGroups = db.moveGroups or {}
    db.assignments = db.assignments or {}
    db.nicknames = db.nicknames or { mine = "", known = {} }
    db.nextID = db.nextID or 1
    db.main = db.main or DEFAULT_PROFILE

    local key = GetUnitName("player", true) .. " - " .. GetRealmName()
    db.chars[key] = db.chars[key] or {}
    char = db.chars[key]
    UseProfile(char.profile and db.profiles[char.profile] and char.profile or db.main)

    ready = true
    for i = 1, #waiting do xpcall(waiting[i], geterrorhandler()) end
    waiting = nil
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    Boot()
end)
