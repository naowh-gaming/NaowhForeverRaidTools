-- RaidTools.lua: raid leader helpers: whisper and guild invites, auto-promote, the break timer, auto-repair and the loot reminder.
local _, RT = ...

local RaidTools = {}
RT.RaidTools = RaidTools

local Display, Comms = RT.Display, RT.Comms

local AIR = { 1, 0.784, 0.239 }
local INK = { 0.961, 0.965, 0.973 }
local STUDIO = { 0.031, 0.035, 0.047 }
local BAR_FONT = 14
local BAR_INSET = 8
local MAX_BREAK_MINUTES = 120
local SAMPLE_SECONDS = 272
local PRINT_AT = { 600, 300, 120, 60, 30, 10 }
local LOOT_SECONDS = 10
local TICK = 0.2

local TEXT_BREAK = "Break"
local TEXT_BREAK_START, TEXT_BREAK_START_ONE = "Break: %d minutes.", "Break: 1 minute."
local TEXT_BREAK_MINUTE = "Break ends in 1 minute."
local TEXT_BREAK_OVER = "Break over."
local TEXT_BREAK_CANCEL = "Break cancelled."
local TEXT_BREAK_LEFT = "Break: %s left."
local TEXT_BREAK_USAGE = "Type /frt break 5 for a 5 minute break, or /frt break 0 to cancel."
local TEXT_PULL_USAGE = "Type /frt pull 10 for a 10 second pull timer, or /frt pull 0 to cancel."
local TEXT_PULL_LEAD = "In a raid, only the leader or an assistant can start a pull timer."
local MAX_PULL_SECONDS = 60
local TEXT_INVITED = "Invited %d guild members."
local TEXT_NO_GUILD = "You are not in a guild."
local TEXT_PROMOTED = "Promoted %d raiders."
local TEXT_NOT_LEADER = "Only the raid leader can promote."
local TEXT_REPAIRED = "Repaired your gear."
local TEXT_LOG_ON, TEXT_LOG_OFF = "Combat log on.", "Combat log off."
local TEXT_LOOT = "Loot the boss"

local events = CreateFrame("Frame")
local bar
local breakEnds, breakLength, breakMine
local printed = {}
local pullCounts = {}
local convertPending = false
local sinceTick = 0
local Apply

local function S()
    return RT.Settings().tools
end

function RaidTools.Words(text)
    local words = {}
    for word in (text or ""):gmatch("[^,]+") do
        word = word:match("^%s*(.-)%s*$"):lower()
        if word ~= "" then words[word] = true end
    end
    return words
end

function RaidTools.Clock(seconds)
    seconds = math.max(0, math.ceil(seconds))
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

function RaidTools.ShouldPromote(member, names, officers)
    if member.rank ~= 0 then return false end
    return names[member.name] or names[member.first] or officers[member.name] or false
end

local function GuildRanks()
    local ranks = {}
    for i = 1, GetNumGuildMembers() do
        local name, _, rankIndex, _, _, _, _, _, online = GetGuildRosterInfo(i)
        if name then ranks[RT.BareName(name)] = { order = rankIndex + 1, online = online, name = name } end
    end
    return ranks
end

local function InGuild(name)
    return GuildRanks()[RT.BareName(name)] ~= nil
end

local function OnWhisper(text, sender)
    if issecretvalue and (issecretvalue(text) or issecretvalue(sender)) then return end
    if IsInGroup() and not RT.CanLead() then return end
    local settings = S()
    if not RaidTools.Words(settings.inviteWords)[text:match("^%s*(.-)%s*$"):lower()] then return end
    if settings.inviteGuildOnly and not InGuild(sender) then return end
    C_PartyInfo.InviteUnit(sender)
end

local function OnInvited(sender)
    if not InGuild(sender) then return end
    AcceptGroup()
    StaticPopup_Hide("PARTY_INVITE")
end

function RaidTools.InviteGuild()
    if not IsInGuild() then
        RT.Print(TEXT_NO_GUILD)
        return
    end
    local mine = RT.BareName(GetUnitName("player", true))
    local count = 0
    for name, member in pairs(GuildRanks()) do
        if member.online and member.order <= S().inviteRank and name ~= mine then
            C_PartyInfo.InviteUnit(member.name)
            count = count + 1
        end
    end
    convertPending = count > 0 and not IsInRaid()
    Apply()
    RT.Print(TEXT_INVITED:format(count))
end

function RaidTools.Promote(report)
    if not (IsInRaid() and UnitIsGroupLeader("player")) then
        if report then RT.Print(TEXT_NOT_LEADER) end
        return
    end
    local settings = S()
    local names, officers = RaidTools.Words(settings.promoteNames), {}
    if settings.promoteOfficers then
        for name, member in pairs(GuildRanks()) do
            if member.order <= settings.officerRank then officers[name] = true end
        end
    end
    local count = 0
    for _, member in ipairs(RT.Roster()) do
        if RaidTools.ShouldPromote(member, names, officers) then
            C_PartyInfo.PromoteToAssistant("raid" .. member.index)
            count = count + 1
        end
    end
    if report then RT.Print(TEXT_PROMOTED:format(count)) end
end

local function StyleBar()
    local settings = S()
    local font = RT.Media.Font(settings.breakFont)
    bar:SetSize(settings.breakWidth, settings.breakHeight)
    bar.border:SetStyle(settings.breakBorderStyle)
    bar.border:SetShown(settings.breakBorder)
    bar:SetStatusBarTexture(RT.Media.Texture(settings.breakTexture))
    bar:SetStatusBarColor(AIR[1], AIR[2], AIR[3])
    local flags = RT.Media.Flags("OUTLINE", settings.breakSlug)
    bar.name:SetFont(font, BAR_FONT, flags)
    bar.time:SetFont(font, BAR_FONT, flags)
end

local function BuildBar()
    if bar then return end
    bar = CreateFrame("StatusBar", nil, Display.Anchor("Break"))
    bar:SetPoint("TOP")
    bar.back = bar:CreateTexture(nil, "BACKGROUND")
    bar.back:SetAllPoints()
    bar.back:SetColorTexture(STUDIO[1], STUDIO[2], STUDIO[3], 0.9)
    bar.border = Display.Border(bar)
    bar.name = bar:CreateFontString(nil, "OVERLAY")
    bar.name:SetPoint("LEFT", BAR_INSET, 0)
    bar.name:SetTextColor(INK[1], INK[2], INK[3])
    bar.time = bar:CreateFontString(nil, "OVERLAY")
    bar.time:SetPoint("RIGHT", -BAR_INSET, 0)
    bar.time:SetTextColor(INK[1], INK[2], INK[3])
    StyleBar()
    bar.name:SetText(TEXT_BREAK)
    bar:Hide()
end

local function PaintBar(left, length)
    BuildBar()
    bar:SetMinMaxValues(0, length)
    bar:SetValue(left)
    bar.time:SetText(RaidTools.Clock(left))
    bar:Show()
end

local function Say(text, warn)
    local settings = S()
    if settings.breakSound then Display.Speak(text) end
    if warn and breakMine and settings.breakAnnounce and IsInRaid() then C_ChatInfo.SendChatMessage(text, "RAID_WARNING") end
end

local function StopBreak()
    breakEnds = nil
    events:SetScript("OnUpdate", nil)
    if bar and not Display.IsUnlocked("Break") then bar:Hide() end
end

local function OnBreakTick(_, elapsed)
    sinceTick = sinceTick + elapsed
    if sinceTick < TICK then return end
    sinceTick = 0
    local left = breakEnds - GetTime()
    if left <= 0 then
        Say(TEXT_BREAK_OVER, true)
        StopBreak()
        return
    end
    for i = 1, #PRINT_AT do
        local mark = PRINT_AT[i]
        if left <= mark and breakLength > mark and not printed[mark] then
            printed[mark] = true
            if S().breakPrint then RT.Print(TEXT_BREAK_LEFT:format(RaidTools.Clock(mark))) end
            if mark == 60 then Say(TEXT_BREAK_MINUTE, true) end
        end
    end
    if S().breakShow then PaintBar(left, breakLength) end
end

local function StartBreak(seconds, mine)
    StopBreak()
    if seconds <= 0 then
        RT.Print(TEXT_BREAK_CANCEL)
        return
    end
    breakLength, breakEnds, breakMine = seconds, GetTime() + seconds, mine
    sinceTick = TICK
    wipe(printed)
    local minutes = math.floor(seconds / 60 + 0.5)
    Say(minutes == 1 and TEXT_BREAK_START_ONE or TEXT_BREAK_START:format(minutes), true)
    events:SetScript("OnUpdate", OnBreakTick)
end

function RaidTools.Break(argument)
    local minutes = tonumber(argument)
    if not minutes or minutes < 0 or minutes > MAX_BREAK_MINUTES then
        RT.Print(TEXT_BREAK_USAGE)
        return
    end
    local seconds = math.floor(minutes * 60)
    if IsInRaid() and not Comms.SendBreak(seconds) then return end
    StartBreak(seconds, true)
end

function RaidTools.Pull(argument)
    local seconds = (argument or "") == "" and S().pullSeconds or tonumber(argument)
    if not seconds or seconds < 0 or seconds > MAX_PULL_SECONDS then
        RT.Print(TEXT_PULL_USAGE)
        return
    end
    if IsInRaid() and not RT.CanLead() then
        RT.Print(TEXT_PULL_LEAD)
        return
    end
    C_PartyInfo.DoCountdown(math.floor(seconds))
end

local function StopPullCount()
    for i = #pullCounts, 1, -1 do
        pullCounts[i]:Cancel()
        pullCounts[i] = nil
    end
end

-- Only stops a log this addon started, so one turned on by hand keeps running.
local function CombatLog()
    local want = S().combatLog and RT.InRaidInstance()
    local db = RT.DB()
    if want and not LoggingCombat() then
        LoggingCombat(true)
        db.combatLogStarted = true
        RT.Print(TEXT_LOG_ON)
    elseif not want and db.combatLogStarted then
        db.combatLogStarted = nil
        if LoggingCombat() then
            LoggingCombat(false)
            RT.Print(TEXT_LOG_OFF)
        end
    end
end

local function CountPull(remaining)
    StopPullCount()
    for n = math.min(S().pullCount, math.floor(remaining)), 1, -1 do
        pullCounts[#pullCounts + 1] = C_Timer.NewTimer(remaining - n, function() Display.Count(n) end)
    end
end

function Apply()
    local settings = S()
    local function Want(event, on)
        if on then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
    Want("CHAT_MSG_WHISPER", settings.inviteWhisper)
    Want("PARTY_INVITE_REQUEST", settings.acceptGuild)
    Want("GROUP_ROSTER_UPDATE", settings.promote or convertPending)
    Want("MERCHANT_SHOW", settings.autoRepair)
    Want("ENCOUNTER_END", settings.lootReminder)
    Want("PLAYER_ENTERING_WORLD", settings.combatLog)
    CombatLog()
    if (settings.inviteGuildOnly or settings.acceptGuild or settings.promoteOfficers) and IsInGuild() then
        C_GuildInfo.GuildRoster()
    end
    if bar then StyleBar() end
    if bar and bar:IsShown() and Display.IsUnlocked("Break") then PaintBar(SAMPLE_SECONDS, SAMPLE_SECONDS) end
end

events:SetScript("OnEvent", function(_, event, a, b, _, _, e)
    if event == "CHAT_MSG_WHISPER" then
        OnWhisper(a, b)
    elseif event == "PARTY_INVITE_REQUEST" then
        OnInvited(a)
    elseif event == "GROUP_ROSTER_UPDATE" then
        if convertPending and not InCombatLockdown() and IsInGroup() and not IsInRaid() and UnitIsGroupLeader("player") then
            convertPending = false
            C_PartyInfo.ConvertToRaid()
        end
        if S().promote then RaidTools.Promote(false) end
    elseif event == "MERCHANT_SHOW" then
        local cost, possible = GetRepairAllCost()
        if CanMerchantRepair() and possible and cost > 0 then
            RepairAllItems(false)
            RT.Print(TEXT_REPAIRED)
        end
    elseif event == "ENCOUNTER_END" then
        if e == 1 and RT.InRaidInstance() then Display.Notice(TEXT_LOOT, LOOT_SECONDS) end
    elseif event == "START_PLAYER_COUNTDOWN" then
        if RT.InRaidInstance() then CountPull(b) end
    elseif event == "CANCEL_PLAYER_COUNTDOWN" then
        StopPullCount()
    elseif event == "PLAYER_ENTERING_WORLD" then
        CombatLog()
    end
end)

RT.Listen("BreakReceived", function(seconds) StartBreak(seconds, false) end)
RT.Listen("SettingsChanged", Apply)
RT.Listen("ProfileChanged", Apply)
RT.Listen("Unlocked", function()
    if Display.IsUnlocked("Break") then
        PaintBar(SAMPLE_SECONDS, SAMPLE_SECONDS)
    elseif bar and not breakEnds then
        bar:Hide()
    end
end)
RT.OnReady(function()
    events:RegisterEvent("START_PLAYER_COUNTDOWN")
    events:RegisterEvent("CANCEL_PLAYER_COUNTDOWN")
    Apply()
end)
