-- RaidToolsPage.lua: the Raid Tools tab: invites, assistants, the break timer and small conveniences, declared as settings cards.
local _, RT = ...

local RaidTools, UI = RT.RaidTools, RT.UI

local KEY = "Raid Leader/Raid Tools"
local LEAD = "Small jobs that save the raid leader time on raid night."
local TEXT_NO_GUILD = "Not in a guild"

local GROUPS = {
    { title = "INVITES", rows = {
        { "toggle", "inviteWhisper", "Invite people who whisper a keyword" },
        { "text", "inviteWords", "Keywords, separated by commas" },
        { "toggle", "inviteGuildOnly", "Guild members only" },
        { "toggle", "acceptGuild", "Accept invites from guild members" },
        { "rank", "inviteRank", "Guild invite: this rank and above" },
        { "button", "Invite guild members", function() RaidTools.InviteGuild() end, "Invite" },
    } },
    { title = "ASSISTANTS", note = "Works while you lead a raid.", rows = {
        { "toggle", "promote", "Promote automatically" },
        { "text", "promoteNames", "Always promote these names" },
        { "toggle", "promoteOfficers", "Promote guild officers" },
        { "rank", "officerRank", "Officers are this rank and above" },
        { "button", "Promote now", function() RaidTools.Promote(true) end, "Promote" },
    } },
    { title = "BREAK TIMER", note = "Start one with /frt break 5. Move the bar with Size and Move.", rows = {
        { "toggle", "breakShow", "Show the break bar" },
        { "toggle", "breakSound", "Speak the start, last minute and end" },
        { "toggle", "breakPrint", "Print the time left in chat" },
        { "toggle", "breakAnnounce", "Announce my breaks as raid warnings" },
        { "slider", "breakWidth", "Bar width", 100, 600, 1 },
        { "slider", "breakHeight", "Bar height", 10, 80, 1 },
        { "texture", "breakTexture", "Bar texture" },
        { "font", "breakFont", "Font" },
        { "toggle", "breakBorder", "Black border" },
    } },
    { title = "PULL TIMER", note = "Start one with /frt pull, or Pull on the Tonight screen. Everyone gets the countdown, the spoken count and the reminders set before the pull.", rows = {
        { "slider", "pullSeconds", "Pull timer length (seconds)", 3, 30, 1 },
        { "slider", "pullCount", "Count the last seconds aloud (0 = off)", 0, 10, 1 },
        { "button", "Start a pull timer", function() RaidTools.Pull() end, "Pull" },
    } },
    { title = "MARKER BARS", note = "Click to mark your target or place a world marker; right-click clears it. Move them with Size and Move.", rows = {
        { "toggle", "targetMarkers", "Target marker bar" },
        { "toggle", "worldMarkers", "World marker bar" },
    } },
    { title = "BOSS BLOCK", note = "Only during raid boss fights; our displays already show what matters.", rows = {
        { "toggle", "blockEmotes", "Hide boss emotes in the middle of the screen" },
        { "toggle", "blockTalkingHead", "Hide the talking head" },
    } },
    { title = "OTHER", rows = {
        { "toggle", "autoRepair", "Repair my gear at merchants" },
        { "toggle", "lootReminder", "Remind me to loot after a raid boss" },
    } },
}

function UI.SettingRows.rank(row)
    local spec
    spec = { key = row[2], label = row[3],
        get = function() return spec.store.Get(spec.key) end,
        set = function(index) if IsInGuild() then spec.store.Set(spec.key, index) end end }
    spec.choice = function()
        local values, order = {}, {}
        for i = 1, IsInGuild() and GuildControlGetNumRanks() or 0 do
            values[i] = GuildControlGetRankName(i)
            order[i] = i
        end
        if #order == 0 then
            values[1], order[1] = TEXT_NO_GUILD, 1
        end
        return values, order
    end
    return spec
end

UI.DeclareGroups(KEY, RT.SettingsStore("tools"), GROUPS)
RT.Window.AddPage("raidtools", "Raid Tools", { settings = KEY, lead = LEAD })
