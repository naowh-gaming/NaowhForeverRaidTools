-- Displays.lua: the Displays tabs: reminder defaults, speech, and the look of each display, declared as settings cards.
local _, RT = ...

local UI, Display = RT.UI, RT.Display

local LEAD = "How reminders and boss bars look and sound. Press Move displays, then Edit beside a display, to change its look on the spot."
local TEXT_SAMPLE = "Play sample"
local SAMPLE_SPEECH = "Spread in 5"
local VOICE_DEFAULT = "First installed voice"
local NO_VOICE = -1

local TABS = {
    { id = "defaults", name = "Reminder defaults", groups = {
        { title = "SPELL REMINDERS", note = "Reminders that carry a spell ID.", rows = {
            { "dropdown", "spellDisplay", "Show as", { "Icon", "Bar", "Text", "Circle" } },
            { "toggle", "spellTTS", "Speak them" },
            { "slider", "spellTTSTimer", "Speak at (seconds left)", 0, 20, 1 },
            { "slider", "spellDuration", "Show this many seconds early", 5, 100, 1 },
            { "slider", "spellCountdown", "Spoken countdown (0 = off)", 0, 5, 1 },
            { "toggle", "showSpellName", "Show the spell name when there is no text" },
        } },
        { title = "TEXT REMINDERS", note = "Reminders with words only.", rows = {
            { "toggle", "textTTS", "Speak them" },
            { "slider", "textTTSTimer", "Speak at (seconds left)", 0, 20, 1 },
            { "slider", "textDuration", "Show this many seconds early", 5, 100, 1 },
            { "slider", "textCountdown", "Spoken countdown (0 = off)", 0, 5, 1 },
        } },
        { title = "WHICH REMINDERS I GET", rows = {
            { "toggle", "useShared", "The raid note" },
            { "toggle", "usePersonal", "My own notes" },
            { "toggle", "ignoreEveryone", "Ignore \"everyone\" reminders" },
            { "toggle", "showAll", "Show ALL reminders, whoever they are for" },
            { "toggle", "shareOnReadyCheck", "As raid leader, send on ready check" },
        } },
    } },
    { id = "speech", name = "Speech", groups = {
        { title = "TEXT-TO-SPEECH", rows = {
            { "toggle", "ttsEnabled", "Use text-to-speech" },
            { "voice", "ttsVoice", "Voice" },
            { "slider", "ttsVolume", "Volume", 0, 100, 1 },
            { "slider", "ttsRate", "Speed", -10, 10, 1 },
            { "button", TEXT_SAMPLE, function() Display.Speak(SAMPLE_SPEECH) end, "Play" },
        } },
    } },
    { id = "text", name = "Text", store = "text", groups = {
        { title = "TEXT DISPLAY", rows = {
            { "dropdown", "grow", "Grow direction", { "Down", "Up" } },
            { "slider", "spacing", "Spacing", -5, 20, 1 },
        } },
        { title = "TEXT LOOK", rows = {
            { "font", "font", "Font" },
            { "slider", "size", "Font size", 10, 80, 1 },
            { "colour", "colour", "Text colour" },
            { "backing", "back", "Background texture" },
            { "colour", "backColour", "Background colour" },
            { "toggle", "border", "Border around the background" },
        } },
    } },
    { id = "bars", name = "Bars", store = "bar", groups = {
        { title = "BAR DISPLAY", rows = {
            { "dropdown", "grow", "Grow direction", { "Down", "Up" } },
            { "slider", "width", "Width", 80, 500, 1 },
            { "slider", "height", "Height", 10, 100, 1 },
            { "slider", "spacing", "Spacing", -5, 20, 1 },
        } },
        { title = "BAR LOOK", rows = {
            { "texture", "texture", "Bar texture" },
            { "colour", "fill", "Bar colour" },
            { "font", "font", "Font" },
            { "slider", "size", "Font size", 8, 40, 1 },
            { "colour", "ink", "Text colour" },
            { "toggle", "border", "Black border" },
        } },
    } },
    { id = "icons", name = "Icons", store = "icon", groups = {
        { title = "ICON DISPLAY", rows = {
            { "dropdown", "grow", "Grow direction", { "Right", "Left", "Down", "Up" } },
            { "slider", "width", "Width", 20, 200, 1 },
            { "slider", "height", "Height", 20, 200, 1 },
            { "slider", "spacing", "Spacing", -5, 20, 1 },
        } },
        { title = "ICON TEXT", rows = {
            { "font", "font", "Font" },
            { "colour", "ink", "Text colour" },
            { "slider", "size", "Name font size", 8, 40, 1 },
            { "slider", "timerSize", "Timer font size", 8, 60, 1 },
            { "toggle", "showTimer", "Show timer text" },
            { "toggle", "showSwipe", "Show swipe" },
            { "toggle", "border", "Black border" },
        } },
    } },
    { id = "circles", name = "Circles", store = "circle", groups = {
        { title = "CIRCLE DISPLAY", note = "One circle at a time: a new circle reminder takes the place of the one showing.", rows = {
            { "dropdown", "shape", "Shape", RT.Media.SHAPES },
            { "slider", "size", "Size", 30, 300, 1 },
            { "colour", "colour", "Ring colour" },
            { "toggle", "showBack", "Show the empty ring behind" },
        } },
        { title = "CIRCLE TEXT", rows = {
            { "font", "font", "Font" },
            { "colour", "ink", "Text colour" },
            { "slider", "textSize", "Name font size", 8, 40, 1 },
            { "slider", "timerSize", "Timer font size", 8, 80, 1 },
            { "toggle", "showTimer", "Show timer text" },
        } },
    } },
    { id = "bossbars", name = "Boss bars", store = "bossBar", groups = {
        { title = "BOSS BARS", note = "The game's boss timeline as bars, in raids only. The game's Boss Timeline setting must stay on.", rows = {
            { "toggle", "enabled", "Show boss bars" },
            { "toggle", "hideBlizzard", "Hide the game's own timeline", hidden = function() return not EncounterTimeline end },
            { "dropdown", "grow", "Grow direction", { "Up", "Down" } },
            { "slider", "width", "Width", 80, 500, 1 },
            { "slider", "height", "Height", 10, 100, 1 },
            { "slider", "spacing", "Spacing", -5, 20, 1 },
        } },
        { title = "BAR LOOK", rows = {
            { "texture", "texture", "Bar texture" },
            { "colour", "fill", "Bar colour" },
            { "font", "font", "Font" },
            { "slider", "size", "Font size", 8, 40, 1 },
            { "colour", "ink", "Text colour" },
            { "toggle", "icon", "Show the spell icon" },
            { "toggle", "border", "Black border" },
        } },
    } },
    { id = "emphasized", name = "Emphasized", store = "bossEmph", groups = {
        { title = "EMPHASIZED BOSS BARS", note = "A boss bar close to firing moves here, bigger and in its own colour.", rows = {
            { "toggle", "enabled", "Use emphasized bars" },
            { "slider", "at", "Move bars here at (seconds left)", 3, 30, 1 },
            { "dropdown", "grow", "Grow direction", { "Down", "Up" } },
            { "slider", "width", "Width", 80, 500, 1 },
            { "slider", "height", "Height", 10, 100, 1 },
            { "slider", "spacing", "Spacing", -5, 20, 1 },
        } },
        { title = "BAR LOOK", rows = {
            { "texture", "texture", "Bar texture" },
            { "colour", "fill", "Bar colour" },
            { "font", "font", "Font" },
            { "slider", "size", "Font size", 8, 40, 1 },
            { "colour", "ink", "Text colour" },
            { "toggle", "icon", "Show the spell icon" },
            { "toggle", "border", "Black border" },
        } },
    } },
}

function UI.SettingRows.voice(row)
    local key = row[2]
    local store = RT.SettingsStore()
    return { label = row[3], choice = function()
        local values, order = { [NO_VOICE] = VOICE_DEFAULT }, { NO_VOICE }
        for _, voice in ipairs(C_VoiceChat.GetTtsVoices() or {}) do
            values[voice.voiceID] = voice.name
            order[#order + 1] = voice.voiceID
        end
        return values, order
    end,
        get = function() return store.Get(key) or NO_VOICE end,
        set = function(id) store.Set(key, id ~= NO_VOICE and id or nil) end }
end

for _, tab in ipairs(TABS) do
    local key = "Displays/" .. tab.name
    UI.DeclareGroups(key, RT.SettingsStore(tab.store), tab.groups)
    RT.Window.AddPage("displays." .. tab.id, tab.name, { settings = key, lead = LEAD })
end
