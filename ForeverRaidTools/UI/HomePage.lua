-- HomePage.lua: the Tonight screen: what is loaded for the raid at a glance, with the raid leader's buttons.
local _, RT = ...

local Store, Alerts, Profiles, Versions, UI = RT.Store, RT.Alerts, RT.Profiles, RT.Versions, RT.UI
local Paint, Label, Button = UI.Paint, UI.Label, UI.Button
local PANEL2, RULE, INK, MUTE, AIR, GOOD = UI.PANEL2, UI.RULE, UI.INK, UI.MUTE, UI.AIR, UI.GOOD
local PAD, GAP = UI.PAD, UI.GAP

local CONTENT_TOP = PAD
local PANEL_PAD = 12
local ROW_HEIGHT = 38
local LABEL_WIDTH = 170
local ACTION_WIDTH = 110
local WIDE = UI.GROUP_WIDTH * 2 + GAP * 2
local LEADER_HEIGHT = 164

local LEAD = "Everything the raid needs before the pull, in the order you check it."
local TEXT_BEFORE, TEXT_LEADER, TEXT_REPLACES = "BEFORE THE PULL", "RAID LEADER", "REPLACES YOUR BOSS MOD"
local TEXT_NONE_LOADED, TEXT_NONE = "None loaded", "None"
local TEXT_LOADED = "%s - loaded"
local TEXT_FROM = "Sent by %s"
local TEXT_ALERTS = "%d of %d on"
local TEXT_NOT_RUN = "Not checked yet"
local TEXT_MATCH = "%d of %d match"
local TEXT_SEND, TEXT_BREAK, TEXT_PULL = "Send note", "Break 5 min", "Pull"
local TEXT_NOTHING = "No raid note is loaded."
local TEXT_LEADER_TIP = "Pull starts the pull timer for the whole raid; its length is under Raid Tools. The raid note also goes out by itself on a ready check when that is switched on under All reminders > Defaults."
local TEXT_REPLACES_BODY = "In raids, boss bars and reminders come from this addon alone. Run it without a separate boss mod.\n\nRuns in: raids only.\nDungeons and the open world: off."

local page
local rows = {}

local ROWS = {
    { label = "Profile", action = "Change", open = "profiles", value = function() return Profiles.Active(), INK end },
    { label = "Raid note", action = "Open", open = "notes.shared", value = function()
        local received = Store.Received()
        if received then return TEXT_FROM:format(received.sender), GOOD end
        local id = Store.LoadedID("shared")
        local note = id and Store.Get("shared", id)
        if note then return TEXT_LOADED:format(note.name), GOOD end
        return TEXT_NONE_LOADED, AIR
    end },
    { label = "My note", action = "Open", open = "notes.personal", value = function()
        local id = Store.LoadedID("personal")
        local note = id and Store.Get("personal", id)
        return note and note.name or TEXT_NONE, note and INK or MUTE
    end },
    { label = "Boss reminders", action = "Open", open = "alerts", value = function()
        local list, on = Alerts.List(), 0
        for i = 1, #list do
            if list[i].enabled then on = on + 1 end
        end
        return TEXT_ALERTS:format(on, #list), INK
    end },
    { label = "Raid has the addon", action = "Check", run = function() Versions.Check("A", "ForeverRaidTools") end, value = function()
        local same, total = Versions.Summary()
        if not same then return TEXT_NOT_RUN, MUTE end
        return TEXT_MATCH:format(same, total), same == total and GOOD or AIR
    end },
}

local function Refresh()
    for i = 1, #ROWS do
        local text, colour = ROWS[i].value()
        rows[i]:SetText(text)
        rows[i]:SetTextColor(colour[1], colour[2], colour[3])
    end
end

local function Panel(title, x, y, width, height)
    local panel = CreateFrame("Frame", nil, page, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", x, -y)
    panel:SetSize(width, height)
    Paint(panel, PANEL2, RULE)
    local heading = Label(panel, UI.BODY_SIZE, INK)
    heading:SetPoint("TOPLEFT", PANEL_PAD, -PANEL_PAD)
    heading:SetText(title)
    return panel
end

local function Build(parent)
    page = parent

    local top = PANEL_PAD + UI.BODY_SIZE + GAP * 2
    local before = Panel(TEXT_BEFORE, PAD, CONTENT_TOP, WIDE, top + #ROWS * ROW_HEIGHT + PANEL_PAD)
    for i = 1, #ROWS do
        local spec = ROWS[i]
        local y = -(top + (i - 1) * ROW_HEIGHT + ROW_HEIGHT / 2)
        local label = Label(before, UI.BODY_SIZE, MUTE)
        label:SetPoint("LEFT", before, "TOPLEFT", PANEL_PAD, y)
        label:SetText(spec.label)
        local action = Button(before, spec.action, false, function()
            if spec.open then RT.Window.Open(spec.open) else spec.run() end
        end)
        action.fixed = true
        action:SetWidth(ACTION_WIDTH)
        action:SetPoint("RIGHT", before, "TOPRIGHT", -PANEL_PAD, y)
        local value = Label(before, UI.BODY_SIZE, INK)
        value:SetPoint("LEFT", before, "TOPLEFT", PANEL_PAD + LABEL_WIDTH, y)
        value:SetPoint("RIGHT", action, "LEFT", -GAP * 2, 0)
        value:SetWordWrap(false)
        rows[i] = value
    end

    local side = PAD + WIDE + GAP * 2
    local leader = Panel(TEXT_LEADER, side, CONTENT_TOP, UI.GROUP_WIDTH, LEADER_HEIGHT)
    local send = Button(leader, TEXT_SEND, true, function()
        local text = Store.SharedText()
        if text then RT.Comms.Send(text) else RT.Print(TEXT_NOTHING) end
    end)
    send:SetPoint("TOPLEFT", PANEL_PAD, -top)
    local rest = Button(leader, TEXT_BREAK, false, function() RT.RaidTools.Break("5") end)
    rest:SetPoint("LEFT", send, "RIGHT", GAP, 0)
    local pull = Button(leader, TEXT_PULL, true, function() RT.RaidTools.Pull() end)
    pull:SetPoint("LEFT", rest, "RIGHT", GAP, 0)
    local tip = Label(leader, UI.SMALL_SIZE + 1, MUTE)
    tip:SetPoint("TOPLEFT", send, "BOTTOMLEFT", 0, -GAP * 2)
    tip:SetWidth(UI.GROUP_WIDTH - PANEL_PAD * 2)
    tip:SetText(TEXT_LEADER_TIP)

    local replaces = Panel(TEXT_REPLACES, side, CONTENT_TOP + LEADER_HEIGHT + GAP * 2, UI.GROUP_WIDTH, 150)
    local body = Label(replaces, UI.BODY_SIZE, MUTE)
    body:SetPoint("TOPLEFT", PANEL_PAD, -top)
    body:SetWidth(UI.GROUP_WIDTH - PANEL_PAD * 2)
    body:SetSpacing(2)
    body:SetText(TEXT_REPLACES_BODY)
end

local function RefreshIfShown()
    if page and page:IsShown() then Refresh() end
end

RT.Window.AddPage("home", "Tonight", { lead = LEAD, Build = Build, Show = Refresh })
RT.Listen("NotesChanged", RefreshIfShown)
RT.Listen("ProfileChanged", RefreshIfShown)
RT.Listen("VersionsChanged", RefreshIfShown)
