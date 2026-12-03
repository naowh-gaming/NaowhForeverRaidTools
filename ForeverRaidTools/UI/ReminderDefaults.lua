-- ReminderDefaults.lua: the Defaults and Speech tabs beside All reminders: how reminders show and speak unless a reminder says otherwise.
local _, RT = ...

local UI, Display = RT.UI, RT.Display

local LEAD = "How reminders show and speak unless a reminder says otherwise. Their look is under Size and Move: press Edit beside a display."
local TEXT_SAMPLE = "Play sample"
local SAMPLE_SPEECH = "Spread in 5"
local SAMPLE_COUNT = 3
local VOICE_DEFAULT = "First installed voice"
local NO_VOICE = -1

local TABS = {
    { id = "defaults", name = "Defaults", groups = {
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
        { title = "COUNTDOWN", note = "The spoken 3, 2, 1 before a reminder, an emphasized boss bar or a pull. Naowh needs NaowhUI_Media; without it, text-to-speech counts.", rows = {
            { "dropdown", "countVoice", "Voice", { "Naowh", "Text-to-speech" } },
            { "button", TEXT_SAMPLE, function()
                for n = SAMPLE_COUNT, 1, -1 do C_Timer.After(SAMPLE_COUNT - n, function() Display.Count(n) end) end
            end, "Play" },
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
    local key = "Reminders/" .. tab.name
    UI.DeclareGroups(key, RT.SettingsStore(), tab.groups)
    RT.Window.AddPage("alerts." .. tab.id, tab.name, { settings = key, lead = LEAD })
end
