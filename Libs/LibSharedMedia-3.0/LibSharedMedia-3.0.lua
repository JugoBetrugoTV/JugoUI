--- LibSharedMedia-3.0 provides a shared media repository.
-- @class file
-- @name LibSharedMedia-3.0

local MAJOR, MINOR = "LibSharedMedia-3.0", 8020003
local LibSharedMedia = LibStub:NewLibrary(MAJOR, MINOR)

if not LibSharedMedia then return end

LibSharedMedia.MediaTable = LibSharedMedia.MediaTable or {}
LibSharedMedia.OverrideMedia = LibSharedMedia.OverrideMedia or {}
LibSharedMedia.DefaultMedia = LibSharedMedia.DefaultMedia or {}
LibSharedMedia.MediaList = LibSharedMedia.MediaList or {}

local MediaTable = LibSharedMedia.MediaTable
local OverrideMedia = LibSharedMedia.OverrideMedia
local DefaultMedia = LibSharedMedia.DefaultMedia
local MediaList = LibSharedMedia.MediaList

local CallbackHandler = LibStub("CallbackHandler-1.0")

if not LibSharedMedia.callbacks then
    LibSharedMedia.callbacks = CallbackHandler:New(LibSharedMedia)
end

-- Media types
LibSharedMedia.MediaType = LibSharedMedia.MediaType or {}
LibSharedMedia.MediaType.BACKGROUND = "background"
LibSharedMedia.MediaType.BORDER = "border"
LibSharedMedia.MediaType.FONT = "font"
LibSharedMedia.MediaType.STATUSBAR = "statusbar"
LibSharedMedia.MediaType.SOUND = "sound"

local BACKGROUND = LibSharedMedia.MediaType.BACKGROUND
local BORDER = LibSharedMedia.MediaType.BORDER
local FONT = LibSharedMedia.MediaType.FONT
local STATUSBAR = LibSharedMedia.MediaType.STATUSBAR
local SOUND = LibSharedMedia.MediaType.SOUND

local locale = GetLocale()

-- Default media
local function SetupDefaults()
    -- Backgrounds
    MediaTable[BACKGROUND] = MediaTable[BACKGROUND] or {}
    MediaTable[BACKGROUND]["Blizzard Dialog Background"] = [[Interface\DialogFrame\UI-DialogBox-Background]]
    MediaTable[BACKGROUND]["Blizzard Dialog Background Dark"] = [[Interface\DialogFrame\UI-DialogBox-Background-Dark]]
    MediaTable[BACKGROUND]["Blizzard Dialog Background Gold"] = [[Interface\DialogFrame\UI-DialogBox-Gold-Background]]
    MediaTable[BACKGROUND]["Blizzard Low Health"] = [[Interface\FullScreenTextures\LowHealth]]
    MediaTable[BACKGROUND]["Blizzard Marble"] = [[Interface\FrameGeneral\UI-Background-Marble]]
    MediaTable[BACKGROUND]["Blizzard Out of Control"] = [[Interface\FullScreenTextures\OutOfControl]]
    MediaTable[BACKGROUND]["Blizzard Parchment"] = [[Interface\AchievementFrame\UI-Achievement-Parchment-Horizontal]]
    MediaTable[BACKGROUND]["Blizzard Parchment 2"] = [[Interface\AchievementFrame\UI-GuildAchievement-Parchment-Horizontal]]
    MediaTable[BACKGROUND]["Blizzard Rock"] = [[Interface\FrameGeneral\UI-Background-Rock]]
    MediaTable[BACKGROUND]["Blizzard Tabard Background"] = [[Interface\TabardFrame\TabardFrameBackground]]
    MediaTable[BACKGROUND]["Blizzard Tooltip"] = [[Interface\Tooltips\UI-Tooltip-Background]]
    MediaTable[BACKGROUND]["Solid"] = [[Interface\Buttons\WHITE8X8]]

    -- Borders
    MediaTable[BORDER] = MediaTable[BORDER] or {}
    MediaTable[BORDER]["Blizzard Achievement Wood"] = [[Interface\AchievementFrame\UI-Achievement-WoodBorder]]
    MediaTable[BORDER]["Blizzard Chat Bubble"] = [[Interface\Tooltips\ChatBubble-Backdrop]]
    MediaTable[BORDER]["Blizzard Dialog"] = [[Interface\DialogFrame\UI-DialogBox-Border]]
    MediaTable[BORDER]["Blizzard Dialog Gold"] = [[Interface\DialogFrame\UI-DialogBox-Gold-Border]]
    MediaTable[BORDER]["Blizzard Party"] = [[Interface\CHARACTERFRAME\UI-Party-Border]]
    MediaTable[BORDER]["Blizzard Tooltip"] = [[Interface\Tooltips\UI-Tooltip-Border]]
    MediaTable[BORDER]["None"] = [[Interface\None]]

    -- Fonts
    MediaTable[FONT] = MediaTable[FONT] or {}
    MediaTable[FONT]["Friz Quadrata TT"] = [[Fonts\FRIZQT__.TTF]]
    MediaTable[FONT]["Arial Narrow"] = [[Fonts\ARIALN.TTF]]
    MediaTable[FONT]["Morpheus"] = [[Fonts\MORPHEUS.TTF]]
    MediaTable[FONT]["Skurri"] = [[Fonts\SKURRI.TTF]]

    -- Statusbars
    MediaTable[STATUSBAR] = MediaTable[STATUSBAR] or {}
    MediaTable[STATUSBAR]["Blizzard"] = [[Interface\TargetingFrame\UI-StatusBar]]
    MediaTable[STATUSBAR]["Blizzard Character Skills Bar"] = [[Interface\PaperDollInfoFrame\UI-Character-Skills-Bar]]
    MediaTable[STATUSBAR]["Blizzard Raid Bar"] = [[Interface\RaidFrame\Raid-Bar-Hp-Fill]]
    MediaTable[STATUSBAR]["Solid"] = [[Interface\Buttons\WHITE8X8]]

    -- Sounds
    MediaTable[SOUND] = MediaTable[SOUND] or {}
    MediaTable[SOUND]["None"] = [[Interface\Quiet.ogg]]

    -- Set defaults
    DefaultMedia[BACKGROUND] = "Blizzard Tooltip"
    DefaultMedia[BORDER] = "Blizzard Tooltip"
    DefaultMedia[FONT] = "Friz Quadrata TT"
    DefaultMedia[STATUSBAR] = "Blizzard"
    DefaultMedia[SOUND] = "None"
end

SetupDefaults()

--- Register a new media file.
-- @param mediatype The type of media (see MediaType)
-- @param key The key/name for the media
-- @param data The file path
-- @param langmask Optional language mask
function LibSharedMedia:Register(mediatype, key, data, langmask)
    if type(mediatype) ~= "string" then
        error(MAJOR..":Register(mediatype, key, data[, langmask]): 'mediatype' - string expected.", 2)
    end
    if type(key) ~= "string" then
        error(MAJOR..":Register(mediatype, key, data[, langmask]): 'key' - string expected.", 2)
    end

    mediatype = mediatype:lower()
    if not MediaTable[mediatype] then
        MediaTable[mediatype] = {}
    end

    if langmask and not (langmask:find(locale) or langmask == true) then
        return false
    end

    MediaTable[mediatype][key] = data
    MediaList[mediatype] = nil -- Invalidate list cache

    self.callbacks:Fire("LibSharedMedia_Registered", mediatype, key)
    return true
end

--- Fetch a media file.
-- @param mediatype The type of media
-- @param key The key/name for the media
function LibSharedMedia:Fetch(mediatype, key)
    if not mediatype then return nil end
    mediatype = mediatype:lower()

    if not MediaTable[mediatype] then
        return nil
    end

    if OverrideMedia[mediatype] then
        return MediaTable[mediatype][OverrideMedia[mediatype]]
    end

    if not key then
        key = DefaultMedia[mediatype]
    end

    return MediaTable[mediatype][key] or MediaTable[mediatype][DefaultMedia[mediatype]]
end

--- Check if a media file is valid.
-- @param mediatype The type of media
-- @param key The key/name for the media
function LibSharedMedia:IsValid(mediatype, key)
    if not mediatype then return false end
    mediatype = mediatype:lower()
    return MediaTable[mediatype] and MediaTable[mediatype][key] and true or false
end

--- Get a hash table of all registered media of a type.
-- @param mediatype The type of media
function LibSharedMedia:HashTable(mediatype)
    if not mediatype then return nil end
    mediatype = mediatype:lower()
    return MediaTable[mediatype]
end

--- Get a sorted list of all registered media of a type.
-- @param mediatype The type of media
function LibSharedMedia:List(mediatype)
    if not mediatype then return nil end
    mediatype = mediatype:lower()

    if not MediaList[mediatype] then
        if not MediaTable[mediatype] then return nil end

        local list = {}
        for key in pairs(MediaTable[mediatype]) do
            tinsert(list, key)
        end
        table.sort(list)
        MediaList[mediatype] = list
    end

    return MediaList[mediatype]
end

--- Set the default media for a type.
-- @param mediatype The type of media
-- @param key The key/name for the media
function LibSharedMedia:SetDefault(mediatype, key)
    if not mediatype then return end
    mediatype = mediatype:lower()
    DefaultMedia[mediatype] = key
end

--- Get the default media for a type.
-- @param mediatype The type of media
function LibSharedMedia:GetDefault(mediatype)
    if not mediatype then return nil end
    mediatype = mediatype:lower()
    return DefaultMedia[mediatype]
end

--- Set a global override for a media type.
-- @param mediatype The type of media
-- @param key The key/name for the media
function LibSharedMedia:SetGlobal(mediatype, key)
    if not mediatype then return end
    mediatype = mediatype:lower()

    if key then
        OverrideMedia[mediatype] = key
    else
        OverrideMedia[mediatype] = nil
    end

    self.callbacks:Fire("LibSharedMedia_SetGlobal", mediatype, key)
end

--- Get the global override for a media type.
-- @param mediatype The type of media
function LibSharedMedia:GetGlobal(mediatype)
    if not mediatype then return nil end
    mediatype = mediatype:lower()
    return OverrideMedia[mediatype]
end
