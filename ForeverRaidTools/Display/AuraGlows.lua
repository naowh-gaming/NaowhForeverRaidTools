-- AuraGlows.lua: coloured borders the game shows on the default raid frames of raiders who have a chosen kind of aura.
local _, RT = ...

local AuraGlows = {}
RT.AuraGlows = AuraGlows

local MAX_GLOWS = 6
local LEVEL_ABOVE = 5
local WATCH = { "My dispels", "Any dispel", "Boss debuff", "Buff by ID" }
local NEW_GLOW = { name = "Dispel me", enabled = true, watch = "My dispels", spellIDs = "", size = 2 }
local NEW_COLOUR = { r = 1, g = 0.784, b = 0.239 }

AuraGlows.MAX, AuraGlows.WATCH = MAX_GLOWS, WATCH

local events = CreateFrame("Frame")
local overlays = {}
local applied
local hooked = false

local function S()
    return RT.Settings().auraGlows
end

function AuraGlows.List()
    return RT.DB().auraGlows
end

function AuraGlows.Trigger(glow)
    if glow.watch == "My dispels" then return "HARMFUL|RAID" end
    if glow.watch == "Any dispel" then return "HARMFUL|RAID_PLAYER_DISPELLABLE" end
    if glow.watch == "Boss debuff" then return "HARMFUL", { isBossAura = true } end
    local ids, any = {}, false
    for id in (glow.spellIDs or ""):gmatch("%d+") do
        ids[tonumber(id)] = true
        any = true
    end
    if any then return "HELPFUL", { includeSpellIDs = ids } end
end

function AuraGlows.Signature(list, settings)
    local parts = { tostring(settings.enabled) }
    for i = 1, #list do
        local glow = list[i]
        parts[#parts + 1] = table.concat({ tostring(glow.enabled), glow.watch, glow.spellIDs, glow.size,
            glow.colour.r, glow.colour.g, glow.colour.b }, "\031")
    end
    return table.concat(parts, "\030")
end

local function Key(i)
    return "glow" .. i
end

local function NewOverlay(frame)
    local container = CreateFrame("AuraContainer", nil, frame, "CustomAuraContainerTemplate")
    container:SetAllPoints()
    container:SetFrameLevel(frame:GetFrameLevel() + LEVEL_ABOVE)
    container:SetEditModePreviewEnabled(false)
    container.edges = {}
    for i = 1, MAX_GLOWS do
        local edges = {}
        container.edges[i] = edges
        container:AddAuraSlot(Key(i), "HARMFUL", { initializeFrame = function(button)
            button:SetAllPoints()
            for e = 1, 4 do edges[e] = button:CreateTexture(nil, "OVERLAY") end
            edges[1]:SetPoint("TOPLEFT")
            edges[1]:SetPoint("TOPRIGHT")
            edges[2]:SetPoint("BOTTOMLEFT")
            edges[2]:SetPoint("BOTTOMRIGHT")
            edges[3]:SetPoint("TOPLEFT")
            edges[3]:SetPoint("BOTTOMLEFT")
            edges[4]:SetPoint("TOPRIGHT")
            edges[4]:SetPoint("BOTTOMRIGHT")
        end })
        container:SetAuraSlotEnabled(Key(i), false)
    end
    return container
end

local function Configure(container, list, active)
    for i = 1, MAX_GLOWS do
        local glow = list[i]
        local filter, candidates
        if glow and glow.enabled and active then filter, candidates = AuraGlows.Trigger(glow) end
        if filter then
            local edges, colour = container.edges[i], glow.colour
            for e = 1, 4 do edges[e]:SetColorTexture(colour.r, colour.g, colour.b) end
            edges[1]:SetHeight(glow.size)
            edges[2]:SetHeight(glow.size)
            edges[3]:SetWidth(glow.size)
            edges[4]:SetWidth(glow.size)
            container:SetAuraSlotFilterString(Key(i), filter)
            container:SetAuraSlotCandidateFilters(Key(i), candidates)
        end
        container:SetAuraSlotEnabled(Key(i), filter ~= nil)
    end
end

local function RaidUnit(frame)
    local unit = frame.unit
    return type(unit) == "string" and unit:find("^raid%d+$") and unit or "none"
end

local function Attach(frame)
    if not frame or frame:IsForbidden() then return end
    if not overlays[frame] then
        if RaidUnit(frame) == "none" then return end
        overlays[frame] = NewOverlay(frame)
        applied = nil
    end
    overlays[frame]:SetUnit(RaidUnit(frame))
end

function AuraGlows.Apply()
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    local list, settings = AuraGlows.List(), S()
    if settings.enabled and #list > 0 then
        if not hooked then
            hooked = true
            hooksecurefunc("CompactUnitFrame_SetUnit", function(frame)
                if frame:IsForbidden() then return end
                if overlays[frame] then
                    overlays[frame]:SetUnit(RaidUnit(frame))
                elseif RaidUnit(frame) ~= "none" then
                    AuraGlows.Apply()
                end
            end)
        end
        for i = 1, 40 do Attach(_G["CompactRaidFrame" .. i]) end
        for group = 1, 8 do
            for member = 1, 5 do Attach(_G["CompactRaidGroup" .. group .. "Member" .. member]) end
        end
    end
    local signature = AuraGlows.Signature(list, settings)
    if signature == applied then return end
    applied = signature
    for _, container in pairs(overlays) do Configure(container, list, settings.enabled) end
end

function AuraGlows.Add()
    local list = AuraGlows.List()
    if #list >= MAX_GLOWS then return nil end
    local glow = { colour = { r = NEW_COLOUR.r, g = NEW_COLOUR.g, b = NEW_COLOUR.b } }
    for key, value in pairs(NEW_GLOW) do glow[key] = value end
    list[#list + 1] = glow
    AuraGlows.Apply()
    return glow
end

function AuraGlows.Remove(glow)
    local list = AuraGlows.List()
    for i = 1, #list do
        if list[i] == glow then
            table.remove(list, i)
            break
        end
    end
    AuraGlows.Apply()
end

events:SetScript("OnEvent", AuraGlows.Apply)
RT.Listen("SettingsChanged", AuraGlows.Apply)
RT.Listen("ProfileChanged", AuraGlows.Apply)
RT.OnReady(function()
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
end)
