-- Comms.lua: addon messages: the raid reminders, break timer and version checks from the leader or an assistant, and nicknames from anyone.
local _, RT = ...

local Comms = {}
RT.Comms = Comms

local Store = RT.Store

local PREFIX = "FRT"
local PROTOCOL = "1"
local CHUNK = 200
local MAX_CHUNKS = 80
local SPACING = 0.2
local THROTTLE_WAIT = 1
local STALE_AFTER = 30
local MAX_BREAK = 7200
local Result = Enum.SendAddonMessageResult

local TEXT_NOT_GROUPED = "A note can only be sent in a raid group."
local TEXT_NOT_LEAD = "Only the raid leader or an assistant can send a note."
local TEXT_COMBAT = "Can't send in combat. Send again after the fight."
local TEXT_TOO_LONG = "That note is too long to send."
local TEXT_SENT = "Note sent to the raid."
local TEXT_FAILED = "Sending stopped: the game refused the message (%s)."
local TEXT_RECEIVED = "Raid note received from %s."
local TEXT_ASK_LEAD = "Only the raid leader or an assistant can check versions."
local TEXT_CLEARED = "%s unloaded the raid note."

local outgoing, sending = {}, false
local incoming = {}
local nextMessage = 0

local function Channel()
    if not IsInRaid() then return nil end
    return IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and "INSTANCE_CHAT" or "RAID"
end

local function Escape(text)
    return (text:gsub("~", "~t"):gsub("\r", ""):gsub("\n", "~n"))
end

local function Unescape(text)
    return (text:gsub("~n", "\n"):gsub("~t", "~"))
end

local function ResultName(result)
    for name, value in pairs(Result) do
        if value == result then return name end
    end
    return tostring(result)
end

local function Pump()
    local message = outgoing[1]
    if not message then
        sending = false
        RT.Print(TEXT_SENT)
        return
    end
    local channel = Channel()
    if not channel then
        wipe(outgoing)
        sending = false
        return
    end
    local result = C_ChatInfo.SendAddonMessage(PREFIX, message, channel)
    if result == Result.Success then
        table.remove(outgoing, 1)
        C_Timer.After(SPACING, Pump)
    elseif result == Result.AddonMessageThrottle or result == Result.ChannelThrottle then
        C_Timer.After(THROTTLE_WAIT, Pump)
    else
        wipe(outgoing)
        sending = false
        RT.Print(TEXT_FAILED:format(ResultName(result)))
    end
end

local function Queue(messages)
    wipe(outgoing)
    for i = 1, #messages do outgoing[i] = messages[i] end
    if not sending then
        sending = true
        Pump()
    end
end

local function MaySend()
    if not Channel() then return false, TEXT_NOT_GROUPED end
    if not RT.CanLead() then return false, TEXT_NOT_LEAD end
    if InCombatLockdown() then return false, TEXT_COMBAT end
    return true
end

function Comms.Send(text)
    local ok, why = MaySend()
    if not ok then
        RT.Print(why)
        return false
    end
    local body = Escape(text)
    local total = math.ceil(#body / CHUNK)
    if total > MAX_CHUNKS then
        RT.Print(TEXT_TOO_LONG)
        return false
    end
    nextMessage = nextMessage + 1
    local messages = {}
    for i = 1, total do
        messages[i] = table.concat({ PROTOCOL, "N", nextMessage, i, total, body:sub((i - 1) * CHUNK + 1, i * CHUNK) }, "^")
    end
    Queue(messages)
    return true
end

function Comms.SendBreak(seconds)
    local ok, why = MaySend()
    if not ok then
        RT.Print(why)
        return false
    end
    Queue({ PROTOCOL .. "^B^" .. seconds })
    return true
end

function Comms.SendNickname(nickname, guild)
    local channel = guild and "GUILD" or Channel()
    if channel then C_ChatInfo.SendAddonMessage(PREFIX, PROTOCOL .. "^K^" .. nickname, channel) end
end

function Comms.SendVersionAsk(kind, id, name)
    if not RT.CanLead() then
        RT.Print(TEXT_ASK_LEAD)
        return false
    end
    C_ChatInfo.SendAddonMessage(PREFIX, table.concat({ PROTOCOL, "V", kind, id, name }, "^"), Channel())
    return true
end

function Comms.SendVersion(id, value)
    local channel = Channel()
    if channel then C_ChatInfo.SendAddonMessage(PREFIX, table.concat({ PROTOCOL, "W", id, value }, "^"), channel) end
end

function Comms.SendClear()
    if not MaySend() then return end
    Queue({ PROTOCOL .. "^C" })
end

local function Trusted(sender)
    local member = RT.Notes.FindMember(RT.Roster(), RT.BareName(sender))
    return member ~= nil and member.rank > 0
end

local function IsMe(sender)
    local name, mine = RT.BareName(sender), RT.BareName(GetUnitName("player", true))
    if name:find(" ") then return name == mine end
    return name == mine:match("^%S+")
end

local function OnMessage(text, channel, sender)
    if IsMe(sender) then return end
    local protocol, kind, rest = text:match("^(%d+)%^(%a)%^?(.*)$")
    if protocol ~= PROTOCOL then return end
    if kind == "K" then
        RT.Fire("NicknameReceived", sender, rest, channel)
        return
    end
    if channel ~= "RAID" and channel ~= "INSTANCE_CHAT" then return end
    if not IsInRaid() then return end
    if kind == "W" then
        local id, value = rest:match("^(%d+)%^(.*)$")
        if id then RT.Fire("VersionReceived", sender, id, value) end
        return
    end
    if not Trusted(sender) then return end
    if kind == "V" then
        local what, id, name = rest:match("^(%a)%^(%d+)%^(.*)$")
        if what then RT.Fire("VersionAsked", what, id, name) end
        return
    end

    if kind ~= "B" and not RT.Settings().useShared then return end
    if kind == "C" then
        Store.Unload("shared")
        RT.Print(TEXT_CLEARED:format(sender))
        return
    end
    if kind == "B" then
        local seconds = tonumber(rest)
        if seconds and seconds >= 0 and seconds <= MAX_BREAK then RT.Fire("BreakReceived", seconds) end
        return
    end
    if kind ~= "N" then return end

    local id, index, total, body = rest:match("^(%d+)%^(%d+)%^(%d+)%^(.*)$")
    index, total = tonumber(index), tonumber(total)
    if not index or total < 1 or total > MAX_CHUNKS or index < 1 or index > total then return end

    local now = GetTime()
    for stale, pending in pairs(incoming) do
        if now - pending.at > STALE_AFTER then incoming[stale] = nil end
    end
    local key = sender .. "\031" .. id
    local buffer = incoming[key]
    if not buffer or now - buffer.at > STALE_AFTER or buffer.total ~= total then
        buffer = { total = total, parts = {}, count = 0 }
        incoming[key] = buffer
    end
    buffer.at = now
    if not buffer.parts[index] then
        buffer.parts[index] = body
        buffer.count = buffer.count + 1
    end
    if buffer.count < total then return end

    incoming[key] = nil
    Store.Receive(Unescape(table.concat(buffer.parts)), sender)
    RT.Print(TEXT_RECEIVED:format(sender))
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, prefix, text, channel, sender)
    if event == "CHAT_MSG_ADDON" then
        if prefix == PREFIX then OnMessage(text, channel, sender) end
    elseif event == "READY_CHECK" then
        local shared = Store.SharedText()
        if shared and RT.Settings().shareOnReadyCheck and UnitIsGroupLeader("player") then Comms.Send(shared) end
    end
end)

RT.OnReady(function()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    events:RegisterEvent("CHAT_MSG_ADDON")
    events:RegisterEvent("READY_CHECK")
end)
