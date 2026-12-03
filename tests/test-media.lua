-- test-media.lua: checks the font and texture lists and what an unknown or missing name falls back to.
local checks = 0
local function eq(got, want, what)
    checks = checks + 1
    if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end

local locale, shared = "enUS", nil
local env = setmetatable({
    STANDARD_TEXT_FONT = "game.ttf",
    GetLocale = function() return locale end,
    LibStub = function() return shared end,
}, { __index = _G })
local RT = { MEDIA = { font = "naowh.ttf", texture = "naowh.tga", ring = "ring.tga", disc = "disc.tga", pixels = "pixels.tga", pixelsTextured = "textured.tga" } }
local chunk = assert(loadfile("ForeverRaidTools/Core/Media.lua"))
setfenv(chunk, env)
chunk("ForeverRaidTools", RT)
local M = RT.Media

eq(M.Fonts()[1], "Naowh", "Naowh is the first font")
eq(M.Font("Naowh"), "naowh.ttf", "the Naowh font")
eq(M.Font(nil), "naowh.ttf", "no name is Naowh")
eq(M.Font("Gone"), "naowh.ttf", "an unknown font is Naowh")
eq(M.Font("Arial Narrow"), "Fonts\\ARIALN.TTF", "a game font")
eq(M.Texture("Flat"), "Interface\\Buttons\\WHITE8x8", "a game texture")
eq(M.Texture("Gone"), "naowh.tga", "an unknown texture is Naowh")
eq(M.Backings()[1], "None", "a background can be none")
eq(M.Shape("Disc") .. M.Shape("Ring") .. M.Shape(nil), "disc.tgaring.tgaring.tga", "shapes")
eq(M.Border("Solid"), nil, "a solid border has no art")
eq(select(2, M.Border("Pixels")), 0.57, "Pixels is tinted grey")
eq(M.Border("Pixels Textured"), "textured.tga", "Pixels Textured art")

locale = "koKR"
eq(M.Font("Naowh"), "game.ttf", "the game's font where Naowh has no glyphs")
locale = "enUS"

shared = {
    List = function(_, kind) return kind == "font" and { "Expressway", "Naowh" } or { "Smooth" } end,
    Fetch = function(_, kind, name) return (name == "Expressway" or name == "Smooth") and kind .. "/" .. name or nil end,
}
eq(table.concat(M.Fonts(), ","), "Naowh,Friz Quadrata,Arial Narrow,Morpheus,Skurri,Expressway", "shared fonts are added once")
eq(M.Font("Expressway"), "font/Expressway", "a shared font")
eq(M.Texture("Smooth"), "statusbar/Smooth", "a shared texture")
eq(M.Font("Naowh"), "naowh.ttf", "Naowh stays the addon's own")

for _, name in ipairs(M.POSITIONS) do
    local point = M.Point(name)
    eq(point:match("^%u+$") ~= nil, true, "a position names an anchor point: " .. point)
end
eq(M.Point("Bottom right"), "BOTTOMRIGHT", "two-word positions join up")

print(("test-media: %d checks passed"):format(checks))
