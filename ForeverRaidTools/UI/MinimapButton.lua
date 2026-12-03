-- MinimapButton.lua: the button on the minimap that opens the window; drag it around the minimap edge.
local _, RT = ...

local SIZE = 31
local EDGE_GAP = 5
local BORDER = "Interface\\Minimap\\MiniMap-TrackingBorder"
local BACK = "Interface\\Minimap\\UI-Minimap-Background"

local LOGO_SIZE = 20
local TEXT_TITLE = "NF Raid Tools"
local TEXT_HINT = "Click to open. Drag to move."

local button

local function S()
    return RT.Settings().general
end

local function Place()
    local angle = math.rad(S().minimapAngle)
    local radius = Minimap:GetWidth() / 2 + EDGE_GAP
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function OnDrag()
    local mx, my = Minimap:GetCenter()
    local x, y = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    S().minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx))
    Place()
end

local function Build()
    button = CreateFrame("Button", "ForeverRaidToolsMinimapButton", Minimap)
    button:SetSize(SIZE, SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetTexture(BACK)
    back:SetSize(20, 20)
    back:SetPoint("TOPLEFT", 7, -5)
    local logo = button:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(RT.MEDIA.logo, nil, nil, "TRILINEAR")
    logo:SetSize(LOGO_SIZE, LOGO_SIZE)
    logo:SetPoint("CENTER", back, "CENTER")
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture(BORDER)
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", OnDrag) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnClick", function() RT.Window.Toggle() end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(TEXT_TITLE)
        GameTooltip:AddLine(TEXT_HINT, 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Apply()
    if not S().minimap then
        if button then button:Hide() end
        return
    end
    if not button then Build() end
    Place()
    button:Show()
end

RT.Listen("SettingsChanged", Apply)
RT.Listen("ProfileChanged", Apply)
RT.OnReady(Apply)
