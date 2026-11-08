-- JugoUI localisation core
--
-- One mechanism for every text of the addon: a text is written in the language of the
-- code (German for the settings window and most messages, English for a few tooltips)
-- and JugoUI.T(text) returns its translation for the active language, or the text itself
-- when there is none. Translations live in one table per target language:
--     en   German  -> English     (enUS.lua)
--     de   English -> German      (deDE.lua)
-- Another language is one more JugoUI.Locale.Register("fr", { ... }) call (German
-- source text as the key); it then appears in the language setting and is used by the
-- matching game clients.
--
--     JugoUI.T("Einstellungen")             -- translate a text
--     JugoUI.TF("Entsperrt: %s", names)     -- translate a format string, then format it

local ADDON_NAME, JugoUI = ...

local Locale = { strings = {} }
JugoUI.Locale = Locale

-- Client locale -> language code. German is the language of the code itself, so `de`
-- always exists; any other language needs a registered table, else English is used.
local CLIENT = { deDE = "de", frFR = "fr", esES = "es", esMX = "es", itIT = "it", ruRU = "ru",
                 ptBR = "pt", koKR = "ko", zhCN = "zh", zhTW = "zh" }

-- Merge a table of translations into the language's table.
function Locale.Register(lang, strings)
    local target = Locale.strings[lang]
    if not target then
        target = {}
        Locale.strings[lang] = target
    end
    for source, translation in pairs(strings) do target[source] = translation end
    return target
end

-- Is there a translation table (or, for German, the source language) for this code?
function Locale.IsAvailable(lang)
    return lang == "de" or lang == "en" or Locale.strings[lang] ~= nil
end

-- The values of the language setting: auto, de, en and every other registered language.
function Locale.Choices()
    local list = { "auto", "de", "en" }
    local others = {}
    for lang in pairs(Locale.strings) do
        if lang ~= "de" and lang ~= "en" then others[#others + 1] = lang end
    end
    table.sort(others)
    for _, lang in ipairs(others) do list[#list + 1] = lang end
    return list
end

-- The language in use: the setting, or the client's language when it is "auto".
function JugoUI.ActiveLang()
    local profile = JugoUI.db and JugoUI.db.profile
    local general = profile and profile.general
    local mode = general and general.language
    if mode and mode ~= "auto" and Locale.IsAvailable(mode) then return mode end
    local client = CLIENT[(GetLocale and GetLocale()) or "enUS"]
    if client and Locale.IsAvailable(client) then return client end
    return "en"
end

function JugoUI.T(text)
    if type(text) ~= "string" then return text end
    local strings = Locale.strings[JugoUI.ActiveLang()]
    return strings and strings[text] or text
end

function JugoUI.TF(format, ...)
    return JugoUI.T(format):format(...)
end
