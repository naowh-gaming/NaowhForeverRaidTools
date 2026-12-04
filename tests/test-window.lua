-- test-window.lua: loads the whole addon in TOC order against stand-in game frames, logs in, opens every tab and works each settings control, so a wrong name or a missing field fails here and not in the game.
local checks = 0
local function ok(value, what)
    checks = checks + 1
    if not value then error(what, 2) end
end

local Widget

local function Methods(w)
    return {
        Show = function(self) self.shownState = true end,
        Hide = function(self) self.shownState = false end,
        SetShown = function(self, on) self.shownState = on and true or false end,
        IsShown = function(self) return self.shownState end,
        IsVisible = function(self)
            local f = self
            while f do
                if not f.shownState then return false end
                f = f.parent
            end
            return true
        end,
        SetWidth = function(self, v) self.width = v end,
        SetHeight = function(self, v) self.height = v end,
        SetSize = function(self, x, y) self.width, self.height = x, y end,
        GetWidth = function(self) return self.width or 100 end,
        GetHeight = function(self) return self.height or 20 end,
        GetLeft = function() return 0 end,
        GetRight = function(self) return self.width or 100 end,
        GetTop = function(self) return self.height or 20 end,
        GetBottom = function() return 0 end,
        SetPoint = function(self, point, relative) self.anchoredTo = type(relative) == "table" and relative or nil end,
        GetStringWidth = function(self) return #(self.text or "") * 6 end,
        GetStringHeight = function() return 12 end,
        GetEffectiveScale = function() return 1 end,
        GetScale = function() return 1 end,
        GetFrameLevel = function(self) return self.level or 1 end,
        SetFrameLevel = function(self, v) self.level = v end,
        GetParent = function(self) return self.parent end,
        SetParent = function(self, p) self.parent = p end,
        SetText = function(self, text) self.text = text end,
        SetTexture = function(self, texture) self.texture = texture end,
        GetText = function(self) return self.text or "" end,
        SetScript = function(self, name, fn) self.scripts[name] = fn end,
        GetScript = function(self, name) return self.scripts[name] end,
        HookScript = function(self, name, fn)
            local old = self.scripts[name]
            self.scripts[name] = function(...)
                if old then old(...) end
                fn(...)
            end
        end,
        HasFocus = function() return false end,
        GetVerticalScroll = function(self) return self.scroll or 0 end,
        SetVerticalScroll = function(self, v) self.scroll = v end,
        IsForbidden = function() return false end,
        GetObjectType = function(self) return self.kind end,
        CreateTexture = function(self) return Widget("Texture", self) end,
        CreateFontString = function(self) return Widget("FontString", self) end,
        CreateMaskTexture = function(self) return Widget("Texture", self) end,
        CreateAnimationGroup = function(self) return Widget("AnimationGroup", self) end,
        CreateAnimation = function(self) return Widget("Animation", self) end,
        GetNumPoints = function() return 0 end,
        GetValue = function(self) return self.value or 0 end,
        SetValue = function(self, v) self.value = v end,
        GetMinMaxValues = function() return 0, 1 end,
        GetFont = function() return "font", 12, "" end,
        GetName = function(self) return self.name end,
        IsMouseOver = function() return false end,
        GetCenter = function() return 0, 0 end,
        GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
        GetAttribute = function(self, key) return self.attributes[key] end,
        SetAttribute = function(self, key, value) self.attributes[key] = value end,
        GetChecked = function() return false end,
        GetNumLetters = function() return 0 end,
        GetCursorPosition = function() return 0, 0 end,
        IsMovable = function() return true end,
    }
end

function Widget(kind, parent, name)
    local w = { kind = kind, parent = parent, name = name, shownState = kind ~= "Frame" or true, scripts = {}, attributes = {} }
    local methods = Methods(w)
    return setmetatable(w, { __index = function(_, key)
        if methods[key] then return methods[key] end
        if key:match("^%u") then return function() end end
    end })
end

local errors = {}
local timers, tickers = {}, {}
local loginHandlers = {}
local frames = {}
local Auto
Auto = setmetatable({}, { __index = function() return Auto end, __newindex = function() end,
    __call = function() return nil end })

local env
env = setmetatable({
    CreateFrame = function(kind, name, parent)
        local f = Widget(kind, parent, name)
        if name then env[name] = f end
        frames[#frames + 1] = f
        local register = f.RegisterEvent
        f.RegisterEvent = function(self, event)
            if event == "PLAYER_LOGIN" then loginHandlers[#loginHandlers + 1] = self end
            return register(self, event)
        end
        return f
    end,
    UIParent = Widget("Frame"),
    GameTooltip = Widget("GameTooltip"),
    ColorPickerFrame = Widget("Frame"),
    Minimap = Widget("Frame"),
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end, NewTicker = function(_, fn) tickers[#tickers + 1] = fn; return { Cancel = function() end } end,
        NewTimer = function() return { Cancel = function() end } end },
    hooksecurefunc = function(target, method, hook)
        if type(target) == "string" then return end
        local old = target[method]
        target[method] = function(...)
            old(...)
            hook(...)
        end
    end,
    Mixin = function(object, ...)
        for i = 1, select("#", ...) do
            for k, v in pairs(select(i, ...)) do object[k] = v end
        end
        return object
    end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end,
    strlower = string.lower,
    GetLocale = function() return "enUS" end,
    GetTime = function() return 0 end,
    GetUnitName = function() return "Tester" end,
    UnitName = function() return "Tester" end,
    GetRealmName = function() return "Realm" end,
    GetNumGroupMembers = function() return 0 end,
    GetNumSubgroupMembers = function() return 0 end,
    RegisterStateDriver = function() end,
    SetRaidTarget = function() end,
    SetRaidTargetIconTexture = function() end,
    IsRaidMarkerActive = function() return false end,
    C_CurveUtil = { EvaluateColorValueFromBoolean = function(on, yes, no) return on and yes or no end },
    GetNumGuildMembers = function() return 0 end,
    IsInGuild = function() return false end,
    IsInRaid = function() return false end,
    IsInGroup = function() return false end,
    InCombatLockdown = function() return false end,
    GetInstanceInfo = function() return "Town", "none" end,
    UnitClass = function() return "Warrior", "WARRIOR", 1 end,
    UnitIsGroupLeader = function() return false end,
    UnitGroupRolesAssigned = function() return "NONE" end,
    UnitIsGroupAssistant = function() return false end,
    GetCurrentKeyBoardFocus = function() return nil end,
    IsMouseButtonDown = function() return false end,
    IsAltKeyDown = function() return false end,
    GetCursorPosition = function() return 0, 0 end,
    STANDARD_TEXT_FONT = "font",
    RAID_CLASS_COLORS = {},
    issecretvalue = function() return false end,
    C_VoiceChat = { GetTtsVoices = function() return { { voiceID = 0, name = "Voice A" }, { voiceID = 1, name = "Voice B" } } end },
    C_Spell = { GetSpellName = function() return nil end, GetSpellTexture = function() return nil end },
    C_EncounterTimeline = { HasAnyEvents = function() return false end, GetSortedEventList = function() return {} end,
        AddScriptEvent = function() return 1 end, CancelAllScriptEvents = function() end },
    LibStub = function() return nil end,
    geterrorhandler = function() return function(e) errors[#errors + 1] = e end end,
    SlashCmdList = {},
    UnitPowerType = function() return 0 end,
    CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end,
    SetPortraitTextureFromCreatureDisplayID = function(texture, id) texture.portrait = id end,
    date = os.date,
    time = os.time,
    C_SpecializationInfo = { GetSpecialization = function() return 1 end,
        GetNumSpecializationsForClassID = function() return 3 end,
        GetSpecializationInfo = function(i) return 70 + i, "Spec " .. i, "", 1, "DAMAGER" end },
    ClearCursor = function() end,
    C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
        GetContainerItemID = function() return 20007 end },
    C_Item = { GetItemCount = function() return 2 end, RequestLoadItemDataByID = function() end, DoesItemExistByID = function() return true end,
        GetItemNameByID = function(id) return id == 20007 and "Mageblood Potion" or nil end,
        GetItemInfoInstant = function() return nil end,
        GetItemIconByID = function() return nil end },
    GetClassInfo = function(i) return "Class" .. i, "CLASS" .. i, i end,
}, { __index = function(_, key)
    if _G[key] ~= nil then return _G[key] end
    if key:match("^C_") or key == "Enum" or key == "AnchorUtil" or key == "GridLayoutUtil" then return Auto end
end })

local RT = {}
local files = {}
for line in io.lines("ForeverRaidTools/ForeverRaidTools.toc") do
    if line:match("%.lua%s*$") then files[#files + 1] = line:gsub("\\", "/"):gsub("%s+$", "") end
end
for _, file in ipairs(files) do
    local chunk = assert(loadfile("ForeverRaidTools/" .. file))
    setfenv(chunk, env)
    chunk("ForeverRaidTools", RT)
end
ok(#files > 40, "the TOC lists the addon's files")

for _, handler in ipairs(loginHandlers) do handler.scripts.OnEvent(handler, "PLAYER_LOGIN") end
ok(RT.Settings() ~= nil, "a profile is loaded at login")

local function FlushTimers()
    for _ = 1, 10 do
        local now = timers
        timers = {}
        for _, fn in ipairs(now) do fn() end
        if #timers == 0 then return end
    end
end

RT.Window.Toggle()
FlushTimers()
ok(env.ForeverRaidToolsWindow ~= nil, "the window is built")
ok(pcall(RT.Fire, "TestEnded"), "a test can end before the Timeline page has been opened")

local Settings = RT.Shared.Settings
local PAGES = { "raids.OnyxiasLair", "raids.HyjalSummit", "raids.BarrowDeeps", "home", "notes.shared", "notes.personal", "alerts", "timeline", "alerts.defaults", "alerts.speech",
    "bossbars.general", "bossbars.text", "bossbars.icon", "bossbars.bars", "bossbars.emphasized",
    "bossbars.abilities", "bossbars.game", "aurasounds",
    "auratracking", "auraglows", "buffs", "interrupts", "markers", "raidtools", "ready", "assignments", "versions", "nicknames", "profiles",
    "general", "raidlist" }
for _, id in ipairs(PAGES) do
    RT.Window.Open(id)
    FlushTimers()
    checks = checks + 1
end

RT.Window.Open("auratracking")
RT.AuraTracking.Add()
RT.Fire("SettingsChanged")
FlushTimers()
RT.Window.Open("auraglows")
RT.AuraGlows.Add()
RT.Fire("SettingsChanged")
FlushTimers()

local drawn, heads = 0, 0
for _, f in ipairs(frames) do
    local pools = rawget(f, "pools")
    if pools and pools.setting then
        drawn = drawn + pools.setting.used
        heads = heads + pools.cardHead.used
    end
end
ok(drawn > 100, "settings rows are drawn: " .. drawn)
ok(heads > 20, "cards are drawn: " .. heads)

local worked = 0
for key, page in pairs(Settings.pages) do
    for _, item in ipairs(page.items) do
        for _, row in ipairs(Settings.Rows(item)) do
            if row.kind == "toggle" then
                row.set(not row.get())
                worked = worked + 1
            elseif row.kind == "slider" then
                row.set(row.slider[2])
                worked = worked + 1
            elseif row.kind == "colour" then
                row.set(0.5, 0.5, 0.5)
                worked = worked + 1
            end
        end
        if item.switchSet then item.switchSet(not item.switchGet()) end
    end
    ok(key ~= nil, "a settings page has a key")
end
FlushTimers()
ok(worked > 50, "settings rows were worked: " .. worked)

local store = RT.SettingsStore("bossBar")
store.Set("width", 400)
ok(Settings.Changed({ store = store, key = "width" }), "a changed setting is marked")
store.Set("width", store.Default("width"))
ok(not Settings.Changed({ store = store, key = "width" }), "a setting back at its default is not marked")

RT.SetProfile("Other")
FlushTimers()
checks = checks + 1

RT.RaidList.Show()
RT.RaidList.Add(12345)
RT.RaidList.Remove(#RT.RaidList.Entries())
ok(#RT.RaidList.Entries() == 11, "a warrior's preset has the common and strength lines: " .. #RT.RaidList.Entries())
ok(RT.RaidList.Count(RT.RaidList.Entries()[1]) == 16, "the Flask line counts every flask")
env.SlashCmdList.FOREVERRAIDLIST()
local addBox
for _, f in ipairs(frames) do
    if f.kind == "EditBox" and f.parent == env.ForeverRaidToolsRaidList then addBox = f end
end
local before = #RT.RaidList.Entries()
addBox.text = "mageblood potion"
addBox.scripts.OnEnterPressed(addBox)
local last = RT.RaidList.Entries()[#RT.RaidList.Entries()]
ok(#RT.RaidList.Entries() == before + 1 and last.item == 20007, "a typed name is found in the bags")
addBox.text = "12345"
addBox.scripts.OnEnterPressed(addBox)
ok(RT.RaidList.Entries()[#RT.RaidList.Entries()].item == 12345, "a typed item ID is added")
local function PresetNames(class, index, role)
    env.UnitClass = function() return class, class, 1 end
    env.C_SpecializationInfo = { GetSpecialization = function() return index end,
        GetSpecializationInfo = function() return 1, "", "", 1, role end }
    RT.RaidList.ResetToPreset()
    local names = {}
    for _, entry in ipairs(RT.RaidList.Entries()) do names[entry.name or entry.item] = true end
    return names
end
local mage = PresetNames("MAGE", 2, "DAMAGER")
ok(mage["Spell Damage Elixir"] and mage["Fire Power Elixir"] and mage["Wizard Oil"], "a fire mage gets spell power, fire power and wizard oil")
ok(not mage["Sharpening Stone or Weightstone"], "a mage gets no weapon stones")
local priest = PresetNames("PRIEST", 2, "HEALER")
ok(priest.Mageblood and priest["Mana Oil"] and not priest["Shadow Power Elixir"], "a healing priest gets healer lines")
RT.RaidList.ResetToPreset()
local Store = RT.Store
local any = Store.New("personal")
Store.Save("personal", any.id, "Any spec", "EncounterID:663;Name:Any spec\n")
local mine = Store.New("personal")
Store.Save("personal", mine.id, "Spec 71", "EncounterID:663;Name:Spec 71\n")
Store.SetAutoLoad(any.id, Store.ALL_SPECS)
ok(Store.AutoLoadFor(663, 72) == any.id, "an All specs note loads for any spec")
Store.SetAutoLoad(mine.id, 71)
ok(Store.AutoLoadFor(663, 71) == mine.id, "a note set to your spec wins over an All specs note")
ok(Store.AutoLoadFor(664, 71) == nil, "nothing loads for a boss with no auto-load note")
RT.Window.Open("notes.personal")
RT.Window.Open("notes.shared")
Store.Receive("EncounterID:663;Name:Raid plan\n", "Leader")
RT.Fire("NotesChanged")
FlushTimers()
RT.Window.Open("raids.OnyxiasLair")
local art
for _, f in ipairs(frames) do
    if rawget(f, "art") and type(f.art) == "table" and rawget(f.art, "texture") then art = f.art.texture end
end
ok(type(art) == "string" and art:find("onyxia_banner", 1, true) ~= nil,
    "Onyxia's Lair opens straight on her abilities, with her banner in the title box")
local alertsBefore = #RT.Alerts.List()
for _, f in ipairs(frames) do
    if rawget(f, "spellID") == 18435 and f.add then f.add.scripts.OnClick(f.add) end
end
local made = RT.Alerts.List()[#RT.Alerts.List()]
ok(#RT.Alerts.List() == alertsBefore + 1 and made.spellID == 18435 and made.boss == "Onyxia" and made.encounterID == 1084,
    "+ beside an ability makes a reminder for that boss and ability")
made.roles = { tank = true }
for _, f in ipairs(frames) do
    if (rawget(f, "alert") == made or rawget(f, "first") == made) and f:IsVisible() then f.scripts.OnClick(f, "RightButton") end
end
local function MenuPick(label)
    for _, f in ipairs(frames) do
        if rawget(f, "onChange") and rawget(f, "defaultLabel") == "" and rawget(f, "values") then
            for i, value in ipairs(f.values) do
                if value == label then return f.onChange(value, i) end
            end
        end
    end
    error("no menu item " .. label)
end
local beforeMenu = #RT.Alerts.List()
MenuPick("Duplicate")
local copy = RT.Alerts.List()[#RT.Alerts.List()]
ok(#RT.Alerts.List() == beforeMenu + 1 and copy.spellID == made.spellID, "right-click > Duplicate copies the reminder")
MenuPick("Copy Load")
copy.roles = {}
for _, f in ipairs(frames) do
    if rawget(f, "alert") == copy and f:IsVisible() then f.scripts.OnClick(f, "RightButton") end
end
MenuPick("Paste Load")
ok(copy.roles.tank == true and copy.roles ~= made.roles, "Copy and Paste carry a tab's settings to another reminder")
RT.Alerts.Remove(copy)
for _, f in ipairs(frames) do
    if (rawget(f, "alert") == made or rawget(f, "first") == made) and f:IsVisible() then f.scripts.OnClick(f, "LeftButton") end
end
local count = #RT.Alerts.List()
for _, f in ipairs(frames) do
    if rawget(f, "label") and f.label.text == "DELETE" and f:IsVisible() then f.scripts.OnClick(f) end
end
ok(#RT.Alerts.List() == count, "Delete only asks first")
local popup
for _, f in ipairs(frames) do
    if rawget(f, "onConfirm") then popup = f end
end
ok(popup and popup.shownState and popup.text.text:find("Delete the reminder", 1, true), "a Confirm popup names what it deletes")
popup.onConfirm()
ok(#RT.Alerts.List() == count - 1, "Confirm deletes it")
local function ClickAbility(spellID)
    for _, f in ipairs(frames) do
        if rawget(f, "spellID") == spellID and f.add and f:IsVisible() then return f.scripts.OnClick(f) end
    end
end
ClickAbility(18435)
ok(#RT.Alerts.List() == count, "clicking an ability with no reminder makes one")
ClickAbility(18435)
ok(#RT.Alerts.List() == count, "clicking it again opens that reminder instead of making another")
local function ListedAlone(alert)
    for _, f in ipairs(frames) do
        if rawget(f, "alert") == alert and f:IsVisible() then return true end
    end
    return false
end
local own = RT.Alerts.List()[#RT.Alerts.List()]
ok(own.spellID == 18435 and not ListedAlone(own), "the ability row is its reminder, with no separate row under it")
for _, f in ipairs(frames) do
    if rawget(f, "spellID") == 18435 and f.add and f:IsVisible() then f.add.scripts.OnClick(f.add) end
end
local extra = RT.Alerts.List()[#RT.Alerts.List()]
ok(extra ~= own and extra.spellID == 18435 and ListedAlone(extra), "+ adds another reminder, listed under the ability")
RT.Alerts.Remove(extra)
local testPull
for _, f in ipairs(frames) do
    if rawget(f, "label") and f.label.text == "TEST PULL" and f:IsVisible() then testPull = f end
end
testPull.scripts.OnClick(testPull)
ok(RT.Engine.IsTestPull() and testPull.label.text == "STOP TEST", "Test pull on a boss page starts a fake pull of that boss")
testPull.scripts.OnClick(testPull)
ok(not RT.Engine.IsTestPull() and testPull.label.text == "TEST PULL", "and pressing it again stops it")
local function Visible(text)
    for _, f in ipairs(frames) do
        if rawget(f, "label") and f.label.text == text and f:IsVisible() then return f end
    end
end
local aurasButton = Visible("AURAS")
aurasButton.scripts.OnClick(aurasButton)
local auraBox
for _, f in ipairs(frames) do
    if f.scripts.OnEnterPressed and f:IsVisible() then auraBox = f end
end
auraBox.text = "18431"
local soundsBefore = #RT.DB().auraSounds
Visible("ADD").scripts.OnClick(Visible("ADD"))
local sound = RT.DB().auraSounds[#RT.DB().auraSounds]
ok(#RT.DB().auraSounds == soundsBefore + 1 and sound.spellID == 18431 and sound.boss == "Onyxia",
    "Auras on a boss page adds a debuff sound for that boss")
ok(RT.AuraTracking.BossDebuffs() == RT.AuraTracking.List()[1], "a new install starts with the boss debuffs icon row")
RT.AuraSounds.Remove(sound)
aurasButton.scripts.OnClick(aurasButton)
ClickAbility(18435)
ok(not Visible("ADD"), "a raid page's reminder editor has no trigger times box")
local beforeCustom = #RT.Alerts.List()
Visible("+ REMINDER").scripts.OnClick(Visible("+ REMINDER"))
local custom = RT.Alerts.List()[#RT.Alerts.List()]
ok(#RT.Alerts.List() == beforeCustom + 1 and custom.encounterID == 1084 and Visible("CREATE") and Visible("ADD"),
    "+ Reminder makes a boss reminder and opens it on All reminders, where its times are set")
RT.Alerts.Remove(custom)
RT.Window.Open("raids.OnyxiasLair")
FlushTimers()
RT.Window.Toggle()
if not RT.Window.Frame():IsShown() then RT.Window.Toggle() end
RT.Fire("AnchorEdit", "Text", RT.Display.Anchor("Text"))
local editPanel
for _, f in ipairs(frames) do
    if rawget(f, "anchoredTo") == RT.Window.Frame() then editPanel = f end
end
ok(editPanel ~= nil, "an Edit panel that would cover the window moves beside it")
local onyxia = Store.New("shared")
Store.Save("shared", onyxia.id, "Ony prog", table.concat({
    "EncounterID:1084;Name:Onyxia",
    "phase:2;at:72;",
    "row:c1;name:Whelps;",
    "cast:18435;ph:1;time:14;dur:2;",
    "cast:c1;ph:2;time:4;dur:20;",
    "time:10;tag:everyone;text:Shield Wall;",
    "time:22;ph:2;tag:everyone;spellid:18435;",
    "time:5;ph:3;tag:everyone;text:Lost;",
}, "\n"))
RT.Timeline.Show("shared", onyxia.id)
FlushTimers()
local castsDrawn, iconsDrawn, flagsDrawn, rows, unplaced = 0, 0, 0, 0, nil
for _, f in ipairs(frames) do
    if rawget(f, "info") and f.shownState then castsDrawn = castsDrawn + 1 end
    if rawget(f, "item") and f.shownState then iconsDrawn = iconsDrawn + 1 end
    if rawget(f, "phase") and f.shownState then flagsDrawn = flagsDrawn + 1 end
    if rawget(f, "row") and rawget(f, "toggle") and f.shownState then rows = rows + 1 end
    if rawget(f, "text") and type(f.text) == "table" and (f.text.text or ""):find("no phase time", 1, true) and f.shownState then
        unplaced = f.text.text
    end
end
ok(castsDrawn == 2, "the timeline draws each timed cast: " .. castsDrawn)
ok(iconsDrawn == 2, "and each placed reminder: " .. iconsDrawn)
ok(flagsDrawn == 2, "Pull and Phase 2 flags: " .. flagsDrawn)
ok(rows == 11, "Onyxia's 10 abilities plus the Whelps row: " .. rows)
ok(unplaced == "1 with no phase time", "a reminder in a phase with no start time is counted: " .. tostring(unplaced))
for _, f in ipairs(frames) do
    if rawget(f, "label") and f.label.text == "EDIT TIMINGS" then f.scripts.OnClick(f) end
end
for _, f in ipairs(frames) do
    if rawget(f, "label") and f.label.text == "+ PHASE" and f.shownState then f.scripts.OnClick(f) end
end
ok(Store.Get("shared", onyxia.id).text:find("phase:3;at:132;", 1, true), "+ Phase adds the next phase a minute after the last")
local icon, timelineView, reminderBox
for _, f in ipairs(frames) do
    if rawget(f, "item") and f.shownState and f.item.reminder.text == "Shield Wall" then icon = f end
    if f.scripts.OnDoubleClick and f.scripts.OnMouseWheel then timelineView = f end
    if rawget(f, "boxes") and rawget(f, "title") then reminderBox = f end
end
icon.scripts.OnMouseDown(icon, "LeftButton")
timelineView.scripts.OnUpdate(timelineView)
ok(reminderBox.shownState and reminderBox.title.text == "EDIT REMINDER", "clicking a reminder opens it")
reminderBox:Hide()
icon.scripts.OnMouseDown(icon, "MiddleButton")
ok(not Store.Get("shared", onyxia.id).text:find("Shield Wall", 1, true), "middle-click deletes a reminder")
Store.Receive(Store.Get("shared", onyxia.id).text, "Leader")
RT.Window.Open("notes.shared")
RT.Window.Open("timeline")
FlushTimers()
for _, f in ipairs(frames) do
    if rawget(f, "onChange") and rawget(f, "values") and f.values[#f.values] == "Received from Leader" then
        f.onChange("Received from Leader")
    end
end
local editShown, receivedIcon = nil, nil
for _, f in ipairs(frames) do
    if rawget(f, "label") and f.label.text == "EDIT TIMINGS" then editShown = f.shownState end
    if rawget(f, "item") and f.shownState then receivedIcon = f end
end
ok(editShown == false, "a received note opens on the Timeline without Edit timings")
local sent = RT.Store.Received().text
receivedIcon.scripts.OnMouseDown(receivedIcon, "MiddleButton")
ok(RT.Store.Received().text == sent, "and its reminders cannot be deleted there")
local raidList = RT.Settings().raidList
local now = os.date("*t")
raidList.open, raidList.day, raidList.hour, raidList.minute = RT.RaidList.OPEN_TIME, RT.RaidList.EVERY_DAY, 0, 0
local function Tick()
    env.ForeverRaidToolsRaidList:Hide()
    for _, fn in ipairs(tickers) do fn() end
    return env.ForeverRaidToolsRaidList:IsShown()
end
RT.Char().raidListShown = nil
ok(Tick(), "the Raid List opens at its day and time")
ok(not Tick(), "once")
raidList.hour, raidList.minute = now.hour, now.min
ok(Tick(), "a new time opens it again the same day")
RT.Window.Open("general")
RT.Window.Move()
FlushTimers()
ok(RT.Display.IsUnlocked() and not RT.Window.Frame():IsShown(), "Size and Move puts the window away")
local reminders = RT.Display.MOVE_GROUPS[4]
ok(RT.Display.IsUnlocked("BossBar") and not RT.Display.IsUnlocked("Text"), "boss bars show and reminders start hidden")
RT.Display.ShowGroup(reminders, true)
ok(RT.Display.IsUnlocked("Text"), "a group can be shown on the move bar")
RT.Display.ShowGroup(reminders, nil)
RT.Display.Lock()
FlushTimers()
ok(not RT.Display.IsUnlocked() and RT.Window.Frame():IsShown(), "Save and exit brings the window back")
ok(#errors == 0, "no errors at login: " .. tostring(errors[1]))
print(("test-window: %d checks passed"):format(checks))
