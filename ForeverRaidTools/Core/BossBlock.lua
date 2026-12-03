-- BossBlock.lua: during a raid boss fight, optionally keeps the boss emote text and the talking head off the screen.
local _, RT = ...

local blocked = {}

local function Block(frame, event)
    frame:UnregisterEvent(event)
    blocked[#blocked + 1] = { frame, event }
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "ENCOUNTER_START" then
        if not RT.InRaidInstance() then return end
        local tools = RT.Settings().tools
        if tools.blockEmotes then Block(RaidWarningFrame, "RAID_BOSS_EMOTE") end
        if tools.blockTalkingHead then Block(TalkingHeadFrame, "TALKINGHEAD_REQUESTED") end
    else
        for i = #blocked, 1, -1 do
            blocked[i][1]:RegisterEvent(blocked[i][2])
            blocked[i] = nil
        end
    end
end)

RT.OnReady(function()
    events:RegisterEvent("ENCOUNTER_START")
    events:RegisterEvent("ENCOUNTER_END")
end)
