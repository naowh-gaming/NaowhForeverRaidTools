-- Media.lua: the fonts, bar textures and border styles a display can use: Naowh's, the game's own, and any LibSharedMedia knows.
local _, RT = ...

local Media = {}
RT.Media = Media

local NAOWH = "Naowh"
local GAME_FONTS = {
    { "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
    { "Arial Narrow", "Fonts\\ARIALN.TTF" },
    { "Morpheus", "Fonts\\MORPHEUS.TTF" },
    { "Skurri", "Fonts\\SKURRI.TTF" },
}
local GAME_TEXTURES = {
    { "Flat", "Interface\\Buttons\\WHITE8x8" },
    { "Blizzard", "Interface\\TargetingFrame\\UI-StatusBar" },
}
local NONE = "None"
local SHAPES = { "Ring", "Disc" }
local SOLID = "Solid"
local BORDERS = { NONE, SOLID, "Pixels", "Pixels Textured" }
local POSITIONS = { "Center", "Top", "Bottom", "Left", "Right", "Top left", "Top right", "Bottom left", "Bottom right" }
local NO_NAOWH_GLYPHS = { koKR = true, zhCN = true, zhTW = true }

Media.NAOWH, Media.NONE, Media.SHAPES, Media.SOLID, Media.BORDERS = NAOWH, NONE, SHAPES, SOLID, BORDERS
Media.POSITIONS = POSITIONS

function Media.Point(position)
    return (position:upper():gsub(" ", ""))
end

local function Shared()
    return LibStub and LibStub("LibSharedMedia-3.0", true)
end

local function Names(own, kind)
    local names, seen = { NAOWH }, { [NAOWH] = true }
    for i = 1, #own do
        names[#names + 1] = own[i][1]
        seen[own[i][1]] = true
    end
    local shared = Shared()
    if shared then
        for _, name in ipairs(shared:List(kind)) do
            if not seen[name] then names[#names + 1] = name end
        end
    end
    return names
end

local function Path(own, kind, name)
    for i = 1, #own do
        if own[i][1] == name then return own[i][2] end
    end
    local shared = Shared()
    return shared and name ~= NAOWH and shared:Fetch(kind, name, true) or nil
end

function Media.Fonts()
    return Names(GAME_FONTS, "font")
end

function Media.Textures()
    return Names(GAME_TEXTURES, "statusbar")
end

function Media.Backings()
    local names = Names(GAME_TEXTURES, "statusbar")
    table.insert(names, 1, NONE)
    return names
end

function Media.Shape(name)
    return name == "Disc" and RT.MEDIA.disc or RT.MEDIA.ring
end

-- The Pixels art is white with its own shading, tinted grey; Pixels Textured carries its colours.
function Media.Border(name)
    if name == "Pixels" then return RT.MEDIA.pixels, 0.57 end
    if name == "Pixels Textured" then return RT.MEDIA.pixelsTextured, 1 end
end

function Media.Font(name)
    local path = Path(GAME_FONTS, "font", name)
    if path then return path end
    return NO_NAOWH_GLYPHS[GetLocale()] and STANDARD_TEXT_FONT or RT.MEDIA.font
end

-- SLUG is the client's font flag for vector-drawn text, which stays sharp when scaled.
function Media.Flags(flags, slug)
    if not slug then return flags end
    return flags == "" and "SLUG" or flags .. ", SLUG"
end

function Media.Texture(name)
    return Path(GAME_TEXTURES, "statusbar", name) or RT.MEDIA.texture
end
