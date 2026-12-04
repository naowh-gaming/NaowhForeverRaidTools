-- MoveBar.lua: the bar across the top of the screen during Size and Move: which groups of displays to show, and Save and exit.
local _, RT = ...

local UI, Display = RT.UI, RT.Display

local TEXT_TITLE, TEXT_SHOW, TEXT_EXIT = "Size and Move", "Show", "Save and exit"
local TOP, PAD, GAP = 24, 12, 6

local bar, title, show, exit
local toggles = {}

local function Paint()
    for _, b in ipairs(toggles) do b:SetPrimary(Display.GroupShown(b.group)) end
end

local function Build()
    bar = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    bar:SetFrameStrata("DIALOG")
    bar:SetPoint("TOP", 0, -TOP)
    bar:SetHeight(UI.BUTTON_HEIGHT + PAD * 2)
    UI.Paint(bar, UI.PANEL2, UI.RULE)
    title = UI.Label(bar, UI.TITLE_SIZE, UI.INK)
    title:SetPoint("LEFT", PAD, 0)
    title:SetText(TEXT_TITLE)
    show = UI.Label(bar, UI.SMALL_SIZE, UI.MUTE)
    show:SetPoint("LEFT", title, "RIGHT", PAD * 2, 0)
    show:SetText(TEXT_SHOW)
    local last = show
    for _, group in ipairs(Display.MOVE_GROUPS) do
        local b = UI.Button(bar, group.label, false, function()
            Display.ShowGroup(group, not Display.GroupShown(group))
        end)
        b.group = group
        b:SetPoint("LEFT", last, "RIGHT", GAP, 0)
        toggles[#toggles + 1] = b
        last = b
    end
    exit = UI.Button(bar, TEXT_EXIT, true, Display.Lock)
    exit:SetPoint("LEFT", last, "RIGHT", PAD * 2, 0)
end

-- Text widths read 0 until the font has drawn and the buttons fit themselves on their own OnUpdate; refit until every one has.
local function Fitted(b)
    local text = b.label:GetStringWidth()
    return text > 0 and b:GetWidth() > text
end

local function Fit()
    local width = PAD * 6 + title:GetStringWidth() + show:GetStringWidth() + exit:GetWidth()
    local ready = title:GetStringWidth() > 0 and show:GetStringWidth() > 0 and Fitted(exit)
    for _, b in ipairs(toggles) do
        width = width + GAP + b:GetWidth()
        ready = ready and Fitted(b)
    end
    bar:SetWidth(width)
    bar:SetScript("OnUpdate", not ready and Fit or nil)
end

RT.Listen("Unlocked", function()
    if not Display.IsUnlocked() then
        if bar then bar:Hide() end
        return
    end
    if not bar then
        Build()
        Fit()
    end
    Paint()
    bar:Show()
end)
