-- MarkersPage.lua: the Marker Bar screen: the bar of target and world markers, with Ready Check and Pull at the end.
local _, RT = ...

local KEY = "Marker Bar"
local LEAD = "Left-click a symbol to mark your target, right-click to place its world marker; hold Shift to clear. Move it with Size and Move."

local GROUPS = {
    { title = "MARKER BAR", rows = {
        { "toggle", "enabled", "Show the marker bar" },
        { "dropdown", "visibility", "Show it", RT.Markers.VISIBILITY },
        { "toggle", "utility", "Ready check and pull buttons" },
        { "slider", "size", "Button size", 14, 60, 1 },
        { "slider", "spacing", "Spacing", 0, 20, 1 },
    } },
    { title = "LOOK", rows = {
        { "backing", "back", "Background texture" },
        { "colour", "backColour", "Background colour" },
        { "toggle", "border", "Border" },
        { "dropdown", "borderStyle", "Border style", RT.Media.BORDERS, on = "border" },
    } },
}

RT.UI.DeclareGroups(KEY, RT.SettingsStore("markers"), GROUPS)
RT.Window.AddPage("markers", "Marker Bar", { settings = KEY, lead = LEAD })
