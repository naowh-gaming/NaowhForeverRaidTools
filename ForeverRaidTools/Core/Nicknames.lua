-- Nicknames.lua: one nickname per player: yours, the ones other players share, and the places that use them.
local _, RT = ...

local Nicknames = {}
RT.Nicknames = Nicknames

local MAX_BYTES = 75
local GUILD_DELAY, RAID_DELAY = 10, 3
local RAID_CHANNELS = { RAID = true, INSTANCE_CHAT = true }
local WITH_RAID = { Raid = true, Both = true }
local WITH_GUILD = { Guild = true, Both = true }

Nicknames.MAX_LETTERS = 25

local events = CreateFrame("Frame")
local lastCount, raidPending = 0, false
local hooked = false

local function S()
    return RT.Settings().nicknames
end

local function Data()
    return RT.DB().nicknames
end

function Nicknames.Clean(text)
    text = (text or ""):gsub("[%s;:,=|~%^]", "")
    return #text <= MAX_BYTES and text or ""
end

function Nicknames.Find(known, name)
    local entry = known[name] or known[name:match("^%S+")]
    return entry and entry.nick
end

function Nicknames.Of(name)
    if not S().enabled then return nil end
    local data = Data()
    if data.mine ~= "" and name == RT.BareName(GetUnitName("player", true)) then return data.mine end
    return Nicknames.Find(data.known, name)
end

function Nicknames.Mine()
    return Data().mine
end

function Nicknames.Tag()
    local mine = Data().mine
    if S().enabled and mine ~= "" then return mine:lower() end
end

function Nicknames.Set(player, nick)
    player = player:match("^%s*(.-)%s*$"):gsub("%-.*$", "")
    nick = Nicknames.Clean(nick)
    if player == "" or nick == "" then return false end
    Data().known[player:lower()] = { name = player, nick = nick }
    RT.Fire("NicknamesChanged")
    return true
end

function Nicknames.Remove(key)
    local known = Data().known
    if not known[key] then return end
    known[key] = nil
    RT.Fire("NicknamesChanged")
end

function Nicknames.Wipe()
    Data().known = {}
    RT.Fire("NicknamesChanged")
end

function Nicknames.List()
    local list = {}
    for key, entry in pairs(Data().known) do list[#list + 1] = { key = key, name = entry.name, nick = entry.nick } end
    table.sort(list, function(a, b) return a.key < b.key end)
    return list
end

function Nicknames.Import(text)
    local count = 0
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        local player, nick = line:match("^(.-)=(.*)$")
        if player and Nicknames.Set(player, nick) then count = count + 1 end
    end
    return count
end

local function Send(raid, guild, evenEmpty)
    local settings, mine = S(), Data().mine
    if not settings.enabled or (mine == "" and not evenEmpty) then return end
    if raid and WITH_RAID[settings.share] then RT.Comms.SendNickname(mine, false) end
    if guild and WITH_GUILD[settings.share] and IsInGuild() then RT.Comms.SendNickname(mine, true) end
end

function Nicknames.SetMine(text)
    local data = Data()
    local mine = Nicknames.Clean(text)
    if mine ~= data.mine then
        data.mine = mine
        Send(true, true, true)
    end
    RT.Fire("NicknamesChanged")
end

local function OnFrameName(frame)
    if frame:IsForbidden() then return end
    local settings = S()
    if not (settings.enabled and settings.raidFrames) then return end
    local unit = frame.unit
    if not unit or not unit:find("^raid%d+$") then return end
    local name = GetUnitName(unit, true)
    if not name or (issecretvalue and issecretvalue(name)) then return end
    local nick = Nicknames.Of(RT.BareName(name))
    if nick then frame.name:SetText(nick) end
end

local function ApplyFrames()
    if hooked or not S().raidFrames then return end
    hooked = true
    hooksecurefunc("CompactUnitFrame_UpdateName", OnFrameName)
end

events:SetScript("OnEvent", function()
    local count = IsInRaid() and GetNumGroupMembers() or 0
    if count > lastCount and not raidPending then
        raidPending = true
        C_Timer.After(RAID_DELAY, function()
            raidPending = false
            Send(true, false)
        end)
    end
    lastCount = count
end)

RT.Listen("NicknameReceived", function(sender, nick, channel)
    local settings = S()
    if not settings.enabled then return end
    local allowed = RAID_CHANNELS[channel] and WITH_RAID[settings.accept] or channel == "GUILD" and WITH_GUILD[settings.accept]
    if not allowed then return end
    if not Nicknames.Set(sender, nick) then Nicknames.Remove(RT.BareName(sender)) end
end)
RT.Listen("SettingsChanged", ApplyFrames)
RT.Listen("ProfileChanged", ApplyFrames)
RT.OnReady(function()
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    C_Timer.After(GUILD_DELAY, function() Send(true, true) end)
    ApplyFrames()
end)
