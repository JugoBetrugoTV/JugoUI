-- JugoUI Config -- actions that are not a setting
--   * unlock / lock every movable element
--   * role presets (save / load a whole layout per role)
--   * export / import of the profile as text
--   * the reset confirmation

local ADDON_NAME, JugoUI = ...
local Config = JugoUI.Config
local T = Config.T

local function Print(text) JugoUI.Util.Print(text) end

-- ============================================================================
-- Unlock / lock all
-- ============================================================================
local LOCKABLE = {
    { "CastBar",        "Unlock",         "Lock",         "Castbars" },
    { "PlayerBuffs",    "Unlock",         "Lock",         "Buffs/Debuffs" },
    { "UnitFrames",     "UnlockFrames",   "LockFrames",   "Unit-Frames" },
    { "UnitFrames",     "UnlockAuras",    "LockAuras",    "Frame-Auras" },
    { "UnitFrames",     "UnlockCastbars", "LockCastbars", "Frame-Castbars" },
    { "CombatFeedback", "Unlock",         "Lock",         "Combat-Feedback" },
    { "Trinkets",       "Unlock",         "Lock",         "Trinket-Tracker" },
    { "Immunities",     "Unlock",         "Lock",         "Immunitäts-Tracker" },
    { "ArenaFrames",    "Unlock",         "Lock",         "Arena-Frames" },
    { "EnemyCooldowns", "Unlock",         "Lock",         "Gegner-CD-Fenster" },
    { "LossOfControl",  "Unlock",         "Lock",         "Loss-of-Control" },
    { "PrivateAuras",   "Unlock",         "Lock",         "Private Auras" },
    { "CustomBars",     "Unlock",         "Lock",         "Action Bars" },
    { "RaidFrames",     "Unlock",         "Lock",         "Raid-Frames" },
    { "Objectives",     "Unlock",         "Lock",         "Quest-Tracker" },
}
Config.LOCKABLE = LOCKABLE

local function Names(list)
    local seen, out = {}, {}
    for _, name in ipairs(list) do
        if not seen[name] then
            seen[name] = true
            out[#out + 1] = T(name)
        end
    end
    return table.concat(out, ", ")
end

function Config:UnlockAll()
    local done = {}
    for _, def in ipairs(LOCKABLE) do
        local module = JugoUI[def[1]]
        if module and module[def[2]] then
            local ok, err = pcall(module[def[2]], module)
            if ok then done[#done + 1] = def[4] else geterrorhandler()(err) end
        end
    end
    if #done > 0 then
        Print(JugoUI.TF("Entsperrt: %s", Names(done)))
        Print("Elemente ziehen zum Verschieben! (Cooldown-Tracker: Shift+Ziehen, Chat: am Header ziehen)")
    else
        Print("Keine Elemente zum Entsperren.")
    end
    return done
end

function Config:LockAll()
    local done = {}
    for _, def in ipairs(LOCKABLE) do
        local module = JugoUI[def[1]]
        if module and module[def[3]] then
            local ok, err = pcall(module[def[3]], module)
            if ok then done[#done + 1] = def[4] else geterrorhandler()(err) end
        end
    end
    if #done > 0 then
        Print(JugoUI.TF("Gesperrt: %s", Names(done)))
        Print("Positionen gespeichert!")
    end
    return done
end

-- ============================================================================
-- Reset
-- ============================================================================
StaticPopupDialogs["JUGOUI_RESET_CONFIRM"] = {
    text = "Wirklich ALLE JugoUI-Einstellungen zurücksetzen?",
    button1 = YES or "Ja",
    button2 = NO or "Nein",
    OnShow = function(self)
        -- translated when shown: the language is not known at file load
        if self.text and self.text.SetText then self.text:SetText(T("Wirklich ALLE JugoUI-Einstellungen zurücksetzen?")) end
    end,
    OnAccept = function()
        if JugoUI.Database then
            JugoUI.Database:ResetProfile()
            ReloadUI()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- ============================================================================
-- Role presets
-- ============================================================================
Config.ROLE_PRESETS = {
    tank   = { name = "Tank",   color = { 0.2, 0.6, 1.0 }, icon = 132341 },
    healer = { name = "Healer", color = { 0.2, 0.8, 0.2 }, icon = 135915 },
    dps    = { name = "DPS",    color = { 0.9, 0.3, 0.3 }, icon = 132349 },
}

-- profile sections a preset stores
local PRESET_SECTIONS = { "unitframes", "buffs", "playerBuffs", "nameplates", "combatfeedback", "castbar",
                          "chat", "minimap", "actionbars", "custombars", "raidframes", "bigdebuffs" }

local function DeepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = DeepCopy(v) end
    return copy
end

local function CapturePoint(frame)
    if not (frame and frame.GetPoint) then return nil end
    local point, _, relPoint, x, y = frame:GetPoint()
    x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
    if not point then return nil end
    return { point = point, relativePoint = relPoint or point, x = x or 0, y = y or 0 }
end

local function ApplyPoint(frame, pos)
    if not (frame and pos and frame.ClearAllPoints) then return end
    frame:ClearAllPoints()
    frame:SetPoint(pos.point, UIParent, pos.relativePoint, pos.x, pos.y)
end

-- frames whose position a preset keeps: collections and single frames
local COLLECTIONS = {
    { "UnitFrames", "frames", "unitframe_" }, { "CastBar", "bars", "castbar_" },
    { "FCT", "movers", "fct_" }, { "CustomBars", "bars", "custombar_" },
}
local SINGLES = {
    { "Buffs", "buffMover", "buffs" }, { "Buffs", "debuffMover", "debuffs" },
}

local function VisitFrames(visit)
    for _, c in ipairs(COLLECTIONS) do
        local set = JugoUI[c[1]] and JugoUI[c[1]][c[2]]
        if set then
            for name, frame in pairs(set) do visit(c[3] .. name, frame) end
        end
    end
    for _, s in ipairs(SINGLES) do
        local frame = JugoUI[s[1]] and JugoUI[s[1]][s[2]]
        if frame then visit(s[3], frame) end
    end
    if _G.Minimap then visit("minimap", _G.Minimap) end
end

function Config:SavePreset(role)
    local preset = self.ROLE_PRESETS[role]
    local profile = JugoUI.db and JugoUI.db.profile
    if not (preset and profile) then return false end

    local positions = {}
    VisitFrames(function(key, frame) positions[key] = CapturePoint(frame) end)

    local saved = { savedAt = time(), framePositions = positions }
    for _, section in ipairs(PRESET_SECTIONS) do saved[section] = DeepCopy(profile[section] or {}) end

    profile.rolePresets = profile.rolePresets or {}
    profile.rolePresets[role] = saved
    Print(JugoUI.TF("|cff00ff00%s|r-Preset gespeichert!", preset.name))
    return true
end

function Config:HasPreset(role)
    local profile = JugoUI.db and JugoUI.db.profile
    return profile ~= nil and profile.rolePresets ~= nil and profile.rolePresets[role] ~= nil
end

function Config:LoadPreset(role)
    local preset = self.ROLE_PRESETS[role]
    local profile = JugoUI.db and JugoUI.db.profile
    if not (preset and profile) then return false end
    local saved = profile.rolePresets and profile.rolePresets[role]
    if not saved then
        Print(JugoUI.TF("|cffff6600%s|r-Preset ist leer. Speichere zuerst dein Layout!", preset.name))
        return false
    end

    for _, section in ipairs(PRESET_SECTIONS) do
        if saved[section] then profile[section] = DeepCopy(saved[section]) end
    end
    VisitFrames(function(key, frame) ApplyPoint(frame, saved.framePositions and saved.framePositions[key]) end)
    profile.currentPreset = role

    -- switch modules on / off and let every enabled module re-read its settings
    if JugoUI.Core and JugoUI.Core.UpdateAllModules then JugoUI.Core:UpdateAllModules() end
    Print(JugoUI.TF("|cff00ff00%s|r-Preset geladen!", preset.name))
    return true
end

-- ============================================================================
-- Export / import
-- ============================================================================
-- The text is a Lua-style table literal behind a "JugoUI:" prefix. It is READ BY A
-- PARSER of its own (never loadstring), which accepts nothing but tables, strings,
-- numbers and booleans -- a pasted string cannot run code.
local ESCAPES = { ["\\"] = "\\\\", ['"'] = '\\"', ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local UNESCAPES = { n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\" }

local function SortedKeys(tbl)
    local keys = {}
    for k in pairs(tbl) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta < tb end
        return a < b
    end)
    return keys
end

local function Encode(value, out, depth)
    local kind = type(value)
    if kind == "table" then
        if depth > 24 then out[#out + 1] = "nil" return end
        out[#out + 1] = "{"
        local first = true
        for _, k in ipairs(SortedKeys(value)) do
            local v = value[k]
            local vk = type(v)
            if (type(k) == "string" or type(k) == "number") and (vk == "table" or vk == "string" or vk == "number" or vk == "boolean") then
                if not first then out[#out + 1] = "," end
                first = false
                if type(k) == "string" then
                    out[#out + 1] = '["' .. k:gsub('[\\"\n\r\t]', ESCAPES) .. '"]='
                else
                    out[#out + 1] = "[" .. string.format("%.14g", k) .. "]="
                end
                Encode(v, out, depth + 1)
            end
        end
        out[#out + 1] = "}"
    elseif kind == "string" then
        out[#out + 1] = '"' .. value:gsub('[\\"\n\r\t]', ESCAPES) .. '"'
    elseif kind == "number" then
        out[#out + 1] = string.format("%.14g", value)
    elseif kind == "boolean" then
        out[#out + 1] = value and "true" or "false"
    else
        out[#out + 1] = "nil"
    end
end

function Config:SerializeSettings(tbl)
    local out = { "JugoUI:" }
    Encode(tbl, out, 0)
    return table.concat(out)
end

-- Recursive-descent reader. Returns the value, or nil + a message.
local function Decode(text)
    local pos, len = 1, #text
    local function Fail(message) error({ message = message .. " (Zeichen " .. pos .. ")" }, 0) end
    local function Skip()
        pos = text:find("[^%s]", pos) or (len + 1)
    end

    local ReadValue
    local function ReadString()
        pos = pos + 1                                   -- opening quote
        local parts = {}
        while true do
            local stop = text:find('["\\]', pos)
            if not stop then Fail("Text nicht beendet") end
            parts[#parts + 1] = text:sub(pos, stop - 1)
            if text:sub(stop, stop) == '"' then
                pos = stop + 1
                return table.concat(parts)
            end
            local nextChar = text:sub(stop + 1, stop + 1)
            if UNESCAPES[nextChar] then
                parts[#parts + 1] = UNESCAPES[nextChar]
                pos = stop + 2
            else
                parts[#parts + 1] = "\\"                -- an old export did not escape backslashes
                pos = stop + 1
            end
        end
    end

    local function ReadTable(depth)
        if depth > 32 then Fail("Zu tief verschachtelt") end
        pos = pos + 1                                   -- {
        local tbl, index = {}, 1
        while true do
            Skip()
            local c = text:sub(pos, pos)
            if c == "}" then pos = pos + 1 return tbl end
            if c == "" then Fail("Tabelle nicht beendet") end
            if c == "," then
                pos = pos + 1
            elseif c == "[" then
                pos = pos + 1
                Skip()
                local key = ReadValue(depth + 1)
                if type(key) ~= "string" and type(key) ~= "number" then Fail("Ungültiger Schlüssel") end
                Skip()
                if text:sub(pos, pos) ~= "]" then Fail("']' erwartet") end
                pos = pos + 1
                Skip()
                if text:sub(pos, pos) ~= "=" then Fail("'=' erwartet") end
                pos = pos + 1
                Skip()
                tbl[key] = ReadValue(depth + 1)
            else
                tbl[index] = ReadValue(depth + 1)
                index = index + 1
            end
        end
    end

    function ReadValue(depth)
        Skip()
        local c = text:sub(pos, pos)
        if c == "{" then return ReadTable(depth) end
        if c == '"' then return ReadString() end
        if text:sub(pos, pos + 3) == "true" then pos = pos + 4 return true end
        if text:sub(pos, pos + 4) == "false" then pos = pos + 5 return false end
        if text:sub(pos, pos + 2) == "nil" then pos = pos + 3 return nil end
        local number = text:match("^-?%d+%.?%d*[eE][+-]?%d+", pos) or text:match("^-?%d+%.?%d*", pos) or text:match("^-?%.%d+", pos)
        if number then
            pos = pos + #number
            return tonumber(number)
        end
        Fail("Unerwartetes Zeichen")
    end

    local ok, value = pcall(function()
        Skip()
        if text:sub(pos, pos) ~= "{" then Fail("Tabelle erwartet") end
        local result = ReadValue(0)
        Skip()
        if pos <= len then Fail("Text nach dem Ende") end
        return result
    end)
    if ok then return value end
    return nil, type(value) == "table" and value.message or tostring(value)
end
Config.DecodeSettings = Decode

-- Returns the table in an export text, or nil + a message.
function Config:ParseSettings(text)
    if type(text) ~= "string" or text:sub(1, 7) ~= "JugoUI:" then return nil, "Ungültiger Import-Text!" end
    if #text > 2000000 then return nil, "Import-Text zu groß!" end
    local value, err = Decode(text:sub(8))
    if type(value) ~= "table" then return nil, err or "Ungültige Einstellungs-Daten!" end
    return value
end

-- Merge an import into the profile: only sections the profile already has.
function Config:ImportSettings(text)
    local data, err = self:ParseSettings(text)
    if not data then
        print("|cffff0000JugoUI:|r " .. T(err))
        return false
    end
    local profile = JugoUI.db.profile
    for section, value in pairs(data) do
        if profile[section] ~= nil then
            if type(value) == "table" and type(profile[section]) == "table" then
                for k, v in pairs(value) do profile[section][k] = v end
            else
                profile[section] = value
            end
        end
    end
    if self.importFrame then self.importFrame:Hide() end
    Print("Einstellungen erfolgreich importiert! Lade neu …")
    C_Timer.After(0.3, ReloadUI)
    return true
end

-- ---- the two text windows ------------------------------------------------------------------------------------------
local function TextWindow(name, titleText, borderColor, withButton)
    local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    frame:SetSize(500, 350)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    frame:SetBackdropColor(0.03, 0.03, 0.06, 0.98)
    frame:SetBackdropBorderColor(borderColor[1], borderColor[2], borderColor[3], 1)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY")
    title:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    title:SetPoint("TOP", 0, -12)
    title:SetText(titleText)

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -8, -8)
    close:SetNormalFontObject(GameFontNormal)
    close:SetText("X")
    close:GetFontString():SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    close:GetFontString():SetTextColor(0.8, 0.3, 0.3)
    close:SetScript("OnClick", function() frame:Hide() end)
    close:SetScript("OnEnter", function(self) self:GetFontString():SetTextColor(1, 0.4, 0.4) end)
    close:SetScript("OnLeave", function(self) self:GetFontString():SetTextColor(0.8, 0.3, 0.3) end)

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 15, -50)
    scroll:SetPoint("BOTTOMRIGHT", -35, withButton and 50 or 15)

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetMaxLetters(999999)
    edit:SetAutoFocus(false)
    edit:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    edit:SetWidth(430)
    edit:SetTextColor(0.9, 0.9, 0.9)
    edit:SetScript("OnEscapePressed", function() frame:Hide() end)
    scroll:SetScrollChild(edit)

    frame.editBox = edit
    frame.info = frame:CreateFontString(nil, "OVERLAY")
    frame.info:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
    frame.info:SetPoint("TOP", title, "BOTTOM", 0, -4)
    tinsert(UISpecialFrames, name)
    return frame
end

function Config:ShowExportFrame()
    if not self.exportFrame then
        local frame = TextWindow("JugoUI_Export", "|cff00cc66" .. T("Einstellungen exportieren") .. "|r", { 0, 0.6, 0.3 })
        frame.info:SetText("|cffb3b3bc" .. T("Strg+A zum Markieren, Strg+C zum Kopieren") .. "|r")
        self.exportFrame = frame
    end
    local frame = self.exportFrame
    frame.editBox:SetText(self:SerializeSettings(JugoUI.db.profile))
    frame.editBox:SetFocus()
    frame.editBox:HighlightText()
    frame:Show()
end

function Config:ShowImportFrame()
    if not self.importFrame then
        local frame = TextWindow("JugoUI_Import", "|cffffcc00" .. T("Einstellungen importieren") .. "|r", { 0.6, 0.4, 0 }, true)
        frame.info:SetText("|cffb3b3bc" .. T("Exportierte Einstellungen einfügen, dann auf Importieren klicken") .. "|r")

        local button = CreateFrame("Button", nil, frame, "BackdropTemplate")
        button:SetSize(100, 28)
        button:SetPoint("BOTTOM", 0, 15)
        button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = JugoUI.Px(1) })
        button:SetBackdropColor(0.1, 0.3, 0.15, 1)
        button:SetBackdropBorderColor(0, 0.6, 0.3, 1)
        local label = button:CreateFontString(nil, "OVERLAY")
        label:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
        label:SetPoint("CENTER")
        label:SetText(T("Importieren"))
        label:SetTextColor(0, 0.9, 0.4)
        button:SetScript("OnEnter", function(self) self:SetBackdropColor(0.15, 0.4, 0.2, 1) end)
        button:SetScript("OnLeave", function(self) self:SetBackdropColor(0.1, 0.3, 0.15, 1) end)
        button:SetScript("OnClick", function()
            local text = frame.editBox:GetText()
            if text and text ~= "" then
                Config:ImportSettings(text)
            else
                print("|cffff0000JugoUI:|r " .. T("Keine Einstellungen zum Importieren!"))
            end
        end)
        self.importFrame = frame
    end
    self.importFrame.editBox:SetText("")
    self.importFrame.editBox:SetFocus()
    self.importFrame:Show()
end
