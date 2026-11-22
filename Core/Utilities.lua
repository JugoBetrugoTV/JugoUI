-- JugoUI Utilities
-- Helper functions and utility methods

local ADDON_NAME, JugoUI = ...
local C_Spell = JugoUI.CSpell   -- never the global: see Core/Compat.lua

JugoUI.Util = {}
local Util = JugoUI.Util

-- One physical screen pixel (times n) in UI units. A 1-unit line is 1.3 or 1.7 real pixels
-- wide at most UI scales, which makes hairlines blurry or uneven; this keeps them crisp.
-- Falls back to n while the screen size is not known (or on clients without the API).
function Util.Px(n)
    n = n or 1
    if not GetPhysicalScreenSize or not UIParent then return n end
    local _, physH = GetPhysicalScreenSize()
    local uiH = UIParent:GetHeight()
    if type(physH) ~= "number" or type(uiH) ~= "number" or physH <= 0 or uiH <= 0 then return n end
    return n * uiH / physH
end
JugoUI.Px = Util.Px

-- Red -> yellow -> green by health percent, secret-safe: the colour is evaluated by the engine
-- (UnitHealthPercent with a colour curve) and goes straight into SetStatusBarColor, so it works
-- while the health numbers are secret. Returns nil on clients without the API; callers then
-- fall back to a fraction they can compute (or a fixed colour).
local healthCurve
function Util.HealthColorCurve(unit)
    if healthCurve == nil then
        healthCurve = false
        if C_CurveUtil and C_CurveUtil.CreateColorCurve and Enum and Enum.LuaCurveType and CreateColor then
            local ok, curve = pcall(function()
                local c = C_CurveUtil.CreateColorCurve()
                c:SetType(Enum.LuaCurveType.Linear)
                c:AddPoint(0.0, CreateColor(0.90, 0.20, 0.20, 1))
                c:AddPoint(0.5, CreateColor(0.95, 0.75, 0.20, 1))
                c:AddPoint(1.0, CreateColor(0.25, 0.80, 0.30, 1))
                return c
            end)
            if ok and curve then healthCurve = curve end
        end
    end
    if not healthCurve or not UnitHealthPercent then return nil end
    local ok, color = pcall(UnitHealthPercent, unit, true, healthCurve)
    if not (ok and color and color.GetRGB) then return nil end
    local ok2, r, g, b = pcall(color.GetRGB, color)
    if ok2 then return r, g, b end
    return nil
end

-- ---------------------------------------------------------------------------
-- CVar ledger: every game setting JugoUI changes is recorded with the value it had before (first change
-- wins, saved account-wide in db.global). "/jugo restore" puts them all back; a module that gives a CVar
-- back by itself removes the entry. Protected CVars cannot be set in combat: the pcall reports that and
-- the entry stays, so a later restore can still do it.
-- ---------------------------------------------------------------------------
local function Ledger()
    local g = JugoUI.db and JugoUI.db.global
    if not g then return nil end
    if type(g.cvarLedger) ~= "table" then g.cvarLedger = {} end
    return g.cvarLedger
end

function Util.SetCVar(name, value)
    local raw = value
    value = tostring(value)
    local ledger = Ledger()
    if ledger then
        local ok, current = pcall(GetCVar, name)
        if ok and current ~= nil then
            if ledger[name] == nil then
                if current ~= value then ledger[name] = current end     -- remember the first original
            elseif ledger[name] == value then
                ledger[name] = nil                                       -- back to the original: nothing to restore
            end
        end
    end
    local setter = SetCVar or (C_CVar and C_CVar.SetCVar)
    if not setter then return false end
    return (pcall(setter, name, raw))
end

-- Put every recorded CVar back. Returns (restored, left): left = could not be set right now.
function Util.RestoreCVars()
    local ledger = Ledger()
    if not ledger then return 0, 0 end
    local restored, left = 0, 0
    local names = {}
    for name in pairs(ledger) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local setter = SetCVar or (C_CVar and C_CVar.SetCVar)
        if setter and pcall(setter, name, ledger[name]) then
            ledger[name] = nil
            restored = restored + 1
        else
            left = left + 1
        end
    end
    return restored, left
end

function Util.CVarLedgerCount()
    local ledger = Ledger()
    local n = 0
    if ledger then for _ in pairs(ledger) do n = n + 1 end end
    return n
end

-- Round a frame offset to a whole screen pixel. A frame dragged to x = 143.37 renders its text
-- and borders half a pixel off (blurry); positions saved through this land on the pixel grid.
function Util.SnapOffset(v)
    if type(v) ~= "number" then return v end
    local px = Util.Px(1)
    if px <= 0 then return v end
    return math.floor(v / px + 0.5) * px
end

-- Surfaces every frame-like module shares (unit / raid / arena frames, cast bars, panels, bags).
-- One place to restyle them; Design.lua re-exports the table as Design.surface.
Util.Surface = {
    cell    = { 0.070, 0.075, 0.090, 0.95 },   -- matte body of a cell (action button, aura, frame ...)
    ring    = { 1, 1, 1, 0.12 },               -- the 1px ring around a cell
    frame   = { 0.070, 0.075, 0.090, 0.95 },   -- = cell: a unit frame is one big cell
    border  = { 1, 1, 1, 0.12 },               -- = ring, for frames drawn with a backdrop border
    barBg   = { 0.095, 0.100, 0.115, 0.95 },   -- empty part of a health bar
    powerBg = { 0.075, 0.080, 0.095, 0.95 },   -- empty part of a power bar
    -- unit state colours shared by frames and auras
    active  = 0.35,                            -- alpha of the accent on a checked / active cell
}
JugoUI.Surface = Util.Surface

-- ---------------------------------------------------------------------------
-- The cell: ONE look for everything icon-like and frame-like (action buttons, buffs, debuffs,
-- aura icons on unit frames, unit frames themselves ...): a matte body, a 1px ring around it,
-- the content inset by one pixel. The ring is tinted for state (quality, dispel type, threat,
-- class, "checked"); everything else stays neutral. This is the action-bar look.
-- ---------------------------------------------------------------------------
function Util.AddCell(frame)
    if frame.jugoCell then return frame.jugoCell end
    local S = Util.Surface
    local px = Util.Px(1)
    local ring = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    ring:SetPoint("TOPLEFT", -px, px)
    ring:SetPoint("BOTTOMRIGHT", px, -px)
    ring:SetColorTexture(S.ring[1], S.ring[2], S.ring[3], S.ring[4])
    local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    bg:SetAllPoints()
    bg:SetColorTexture(S.cell[1], S.cell[2], S.cell[3], S.cell[4])
    frame.jugoCell = { ring = ring, bg = bg }
    return frame.jugoCell
end

-- Tint the ring (r, g, b, a) or give it back its neutral colour (no arguments).
function Util.CellTint(frame, r, g, b, a)
    local cell = frame and frame.jugoCell
    if not cell then return end
    if r == nil then
        local S = Util.Surface.ring
        cell.ring:SetColorTexture(S[1], S[2], S[3], S[4])
    else
        cell.ring:SetColorTexture(r, g, b, a or 0.9)
    end
end

function Util.CellShow(frame, shown)
    local cell = frame and frame.jugoCell
    if not cell then return end
    cell.ring:SetShown(shown and true or false)
    cell.bg:SetShown(shown and true or false)
end

-- An icon inside a cell: cropped like a spell icon, one pixel from the ring.
function Util.CellIcon(icon, frame, inset)
    if not icon then return end
    local d = Util.Px(inset or 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", frame, "TOPLEFT", d, -d)
    icon:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -d, d)
end

-- The corner texts of a cell, sized for the cell. kind: "count" (bottom right, the big stack /
-- item count), "key" (top right: key binding, aura stack), "time" (bottom centre: remaining time),
-- "name" (bottom centre, small: macro name).
local CELL_TEXT = {
    count = { "BOTTOMRIGHT", -2, 2, 13 },
    key   = { "TOPRIGHT", -2, -2, 11 },
    time  = { "BOTTOM", 0, 2, 11 },
    name  = { "BOTTOM", 0, 2, 10 },
}
function Util.CellText(fs, frame, kind, sizeScale)
    if not fs then return end
    local def = CELL_TEXT[kind]
    if not def then return end
    local font = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
    fs:ClearAllPoints()
    fs:SetPoint(def[1], frame, def[1], def[2], def[3])
    fs:SetFont(font, math.max(8, math.floor(def[4] * (sizeScale or 1) + 0.5)), "OUTLINE")
    fs:SetTextColor(1, 1, 1)
end

-- ---------------------------------------------------------------------------
-- Aura query safety (Retail 12.1)
-- 12.1 turned restricted auras from "returns secret values" into "throws": in
-- arena / M+ / encounters the C_UnitAuras queries error with
--     "Auras cannot be accessed when secret while tainted by 'JugoUI'"
-- Addon code is always tainted, and even Blizzard's pre-filtered queries
-- (HARMFUL|CROWD_CONTROL, HARMFUL|RAID) throw -- there is no permitted path to
-- the data, so the only correct reaction is "nothing readable right now".
--
-- Files that query auras shadow the global at file scope:
--     local C_UnitAuras = JugoUI.SafeAuras
-- Each function comes back pcall-wrapped and returns nothing when the
-- restriction hits. Every call site already treats nil as "no aura" (index
-- loops break, list results are nil-checked), so displays simply stay empty.
-- Only the secret-restriction error is swallowed; any other error is re-raised
-- so genuine bugs still show up in BugSack.
-- NEVER replace the global table itself -- that would taint Blizzard's own
-- aura frames for everyone.
-- ---------------------------------------------------------------------------
do
    local function passResults(ok, ...)
        if ok then return ... end
        local err = ...
        if type(err) == "string" and err:find("secret", 1, true) then return end
        error(err, 0)
    end

    JugoUI.SafeAuras = setmetatable({}, {
        __index = function(proxy, key)
            local real = _G.C_UnitAuras
            local fn = real and real[key]
            if type(fn) ~= "function" and JugoUI.AuraShims then fn = JugoUI.AuraShims[key] end   -- classic polyfills (Compat.lua)
            if type(fn) ~= "function" then return fn end
            local call = function(...) return passResults(pcall(fn, ...)) end
            rawset(proxy, key, call)   -- the API table does not change after load
            return call
        end,
    })
end
local C_UnitAuras = JugoUI.SafeAuras

-- Font for unit/player NAMES. FRIZQT__.TTF lacks Cyrillic on Western clients,
-- so Russian names render as boxes; ARIALN.TTF includes full Cyrillic + Latin
-- and stays crisp. Used wherever a player name is shown.
Util.NAME_FONT = "Fonts\\ARIALN.TTF"

-- String utilities
function Util.Trim(str)
    if type(str) ~= "string" then return "" end
    return str:match("^%s*(.-)%s*$")
end

-- Split on a PLAIN delimiter (it used to be spliced into a Lua pattern, so "."
-- matched every character and "%"/"-"/"(" raised errors or split wrongly).
-- Empty fields are kept: Split("a,,b", ",") -> { "a", "", "b" }.
function Util.Split(str, delimiter)
    local result = {}
    if type(str) ~= "string" then return result end
    if type(delimiter) ~= "string" or delimiter == "" then
        result[1] = str
        return result
    end
    local pos = 1
    while true do
        local from, to = str:find(delimiter, pos, true)
        if not from then
            result[#result + 1] = str:sub(pos)
            return result
        end
        result[#result + 1] = str:sub(pos, from - 1)
        pos = to + 1
    end
end

function Util.FormatNumber(num)
    if type(num) ~= "number" then return "0" end
    if num >= 1e9 then
        return string.format("%.1fB", num / 1e9)
    elseif num >= 1e6 then
        return string.format("%.1fM", num / 1e6)
    elseif num >= 1e5 then
        return string.format("%.0fK", num / 1e3)
    elseif num >= 1e3 then
        return string.format("%.1fK", num / 1e3)
    else
        return tostring(math.floor(num))
    end
end

-- Abbreviated CURRENT health ("379K"), or nil when the value is secret
-- (caller falls back to the percent text, which is always readable).
function Util.HealthShortText(unit)
    local cur = Util.Plain(UnitHealth(unit))
    if cur then return Util.FormatNumber(cur) end
    return nil
end

-- Abbreviated CURRENT power ("250K"), or nil when secret.
function Util.PowerShortText(unit, powerType)
    local cur = Util.Plain(UnitPower(unit, powerType))
    if cur then return Util.FormatNumber(cur) end
    return nil
end

-- Abbreviated "cur / max" ("250K / 379K"), or nil when either value is secret.
function Util.HealthCurMaxText(unit)
    local cur = Util.Plain(UnitHealth(unit))
    local max = Util.Plain(UnitHealthMax(unit))
    if cur and max then return Util.FormatNumber(cur) .. " / " .. Util.FormatNumber(max) end
    return nil
end

function Util.PowerCurMaxText(unit, powerType)
    local cur = Util.Plain(UnitPower(unit, powerType))
    local max = Util.Plain(UnitPowerMax(unit, powerType))
    if cur and max then return Util.FormatNumber(cur) .. " / " .. Util.FormatNumber(max) end
    return nil
end

function Util.FormatTime(seconds)
    if type(seconds) ~= "number" or seconds < 0 then seconds = 0 end
    if seconds >= 86400 then
        return string.format("%dd", math.floor(seconds / 86400))
    elseif seconds >= 3600 then
        return string.format("%dh", math.floor(seconds / 3600))
    elseif seconds >= 60 then
        return string.format("%dm", math.floor(seconds / 60))
    elseif seconds >= 1 then
        return string.format("%ds", math.floor(seconds))
    else
        return string.format("%.1fs", seconds)
    end
end

function Util.FormatMoney(copper)
    if type(copper) ~= "number" or copper < 0 then copper = 0 end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local copperRem = copper % 100

    if gold > 0 then
        return string.format("%dg %ds %dc", gold, silver, copperRem)
    elseif silver > 0 then
        return string.format("%ds %dc", silver, copperRem)
    else
        return string.format("%dc", copperRem)
    end
end

-- Color utilities
function Util.HexToRGB(hex)
    hex = hex:gsub("#", "")
    return tonumber("0x" .. hex:sub(1, 2)) / 255,
           tonumber("0x" .. hex:sub(3, 4)) / 255,
           tonumber("0x" .. hex:sub(5, 6)) / 255
end

function Util.RGBToHex(r, g, b)
    return string.format("%02x%02x%02x", r * 255, g * 255, b * 255)
end

function Util.ColorGradient(perc, ...)
    if perc >= 1 then
        local r, g, b = select(select("#", ...) - 2, ...)
        return r, g, b
    elseif perc <= 0 then
        local r, g, b = ...
        return r, g, b
    end

    local num = select("#", ...) / 3
    local segment, relperc = math.modf(perc * (num - 1))
    local r1, g1, b1, r2, g2, b2 = select((segment * 3) + 1, ...)

    return r1 + (r2 - r1) * relperc,
           g1 + (g2 - g1) * relperc,
           b1 + (b2 - b1) * relperc
end

function Util.GetHealthColor(percent)
    return Util.ColorGradient(percent, 1, 0, 0, 1, 1, 0, 0, 1, 0)
end

-- 12.1: UnitClass() can return a SECRET class token for other units (target of
-- target, some targets in restricted content). Indexing ANY table with a secret
-- key throws, so every class-token lookup for a non-player unit must go through
-- here. Returns the RAID_CLASS_COLORS entry, or nil when the token is missing or
-- secret -- callers then use their neutral fallback colour.
function Util.ClassColorTable(class)
    if class == nil or Util.IsSecret(class) then return nil end
    return RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
end

function Util.GetClassColor(class)
    if class == nil or Util.IsSecret(class) then return 1, 1, 1 end
    local color = JugoUI.Colors.class[class]
    if color then
        return unpack(color)
    end
    return 1, 1, 1
end

-- Theme color utility (centralized - used by all modules)
function Util.GetThemeColor()
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.theme then
        local t = JugoUI.db.profile.theme
        return t.r or 0, t.g or 0.6, t.b or 0.3
    end
    return 0, 0.6, 0.3
end

-- Convert RGB to WoW color code string
function Util.RGBToWowColor(r, g, b)
    return string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255)
end

-- Get theme color as WoW color code
function Util.GetThemeColorCode()
    local r, g, b = Util.GetThemeColor()
    return Util.RGBToWowColor(r, g, b)
end

-- Standard backdrop definition (reduces repetition)
Util.defaultBackdrop = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = JugoUI.Px(1),
}

-- Create a themed frame with standard styling
function Util.CreateThemedFrame(parent, width, height, bgAlpha, borderAlpha)
    local tr, tg, tb = Util.GetThemeColor()
    bgAlpha = bgAlpha or 0.9
    borderAlpha = borderAlpha or 1

    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    if width and height then
        frame:SetSize(width, height)
    end
    frame:SetBackdrop(Util.defaultBackdrop)
    frame:SetBackdropColor(0.02, 0.02, 0.04, bgAlpha)
    frame:SetBackdropBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, borderAlpha)

    return frame
end

-- Create a themed button with hover effects
function Util.CreateThemedButton(parent, width, height, text, onClick)
    local tr, tg, tb = Util.GetThemeColor()

    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)
    btn:SetBackdrop(Util.defaultBackdrop)
    btn:SetBackdropColor(tr * 0.15, tg * 0.15, tb * 0.15, 0.9)
    btn:SetBackdropBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)

    if text then
        local btnText = btn:CreateFontString(nil, "OVERLAY")
        btnText:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
        btnText:SetPoint("CENTER")
        btnText:SetText(text)
        btn.text = btnText
    end

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(tr * 0.3, tg * 0.3, tb * 0.3, 1)
        self:SetBackdropBorderColor(tr, tg, tb, 1)
    end)

    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(tr * 0.15, tg * 0.15, tb * 0.15, 0.9)
        self:SetBackdropBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)
    end)

    if onClick then
        btn:SetScript("OnClick", onClick)
    end

    return btn
end

-- Frame utilities
function Util.CreateBackdrop(frame, template)
    template = template or "default"

    local backdrop = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    backdrop:SetPoint("TOPLEFT", frame, "TOPLEFT", -1, 1)
    backdrop:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 1, -1)
    backdrop:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))

    if template == "default" then
        backdrop:SetBackdrop({
            bgFile = JugoUI.Media.textures.blank,
            edgeFile = JugoUI.Media.textures.blank,
            edgeSize = JugoUI.Px(1),
        })
        backdrop:SetBackdropColor(unpack(JugoUI.Colors.background))
        backdrop:SetBackdropBorderColor(unpack(JugoUI.Colors.border))
    elseif template == "transparent" then
        backdrop:SetBackdrop({
            bgFile = JugoUI.Media.textures.blank,
        })
        backdrop:SetBackdropColor(0, 0, 0, 0.5)
    end

    frame.backdrop = backdrop
    return backdrop
end

function Util.CreateShadow(frame, size)
    size = size or 3

    local shadow = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    shadow:SetPoint("TOPLEFT", frame, "TOPLEFT", -size, size)
    shadow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", size, -size)
    shadow:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 2))
    shadow:SetBackdrop({
        edgeFile = JugoUI.Media.textures.glow,
        edgeSize = size,
    })
    shadow:SetBackdropBorderColor(0, 0, 0, 0.8)

    frame.shadow = shadow
    return shadow
end

function Util.SetFontString(fontString, font, size, style)
    font = font or JugoUI.Media.fonts.normal
    size = size or 12
    style = style or ""

    fontString:SetFont(font, size, style)
    fontString:SetShadowOffset(1, -1)
    fontString:SetShadowColor(0, 0, 0, 0.8)
end

function Util.CreateFontString(parent, font, size, style, layer)
    layer = layer or "OVERLAY"
    local fs = parent:CreateFontString(nil, layer)
    Util.SetFontString(fs, font, size, style)
    return fs
end

function Util.CreateStatusBar(parent, texture, r, g, b)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture(texture or JugoUI.Media.textures.statusbar)
    bar:SetStatusBarColor(r or 1, g or 1, b or 1)

    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(texture or JugoUI.Media.textures.statusbar)
    bg:SetVertexColor(0.2, 0.2, 0.2, 0.8)
    bar.bg = bg

    return bar
end

-- Animation utilities
function Util.FadeIn(frame, duration, startAlpha, endAlpha)
    duration = duration or 0.2
    startAlpha = startAlpha or 0
    endAlpha = endAlpha or 1

    frame:SetAlpha(startAlpha)
    frame:Show()

    local ag = frame.fadeInAG or frame:CreateAnimationGroup()
    frame.fadeInAG = ag
    ag:Stop()

    local fade = ag.fadeIn or ag:CreateAnimation("Alpha")
    ag.fadeIn = fade
    fade:SetFromAlpha(startAlpha)
    fade:SetToAlpha(endAlpha)
    fade:SetDuration(duration)
    fade:SetSmoothing("IN")

    ag:SetScript("OnFinished", function()
        frame:SetAlpha(endAlpha)
    end)

    ag:Play()
end

function Util.FadeOut(frame, duration, startAlpha, endAlpha)
    duration = duration or 0.2
    startAlpha = startAlpha or 1
    endAlpha = endAlpha or 0

    frame:SetAlpha(startAlpha)

    local ag = frame.fadeOutAG or frame:CreateAnimationGroup()
    frame.fadeOutAG = ag
    ag:Stop()

    local fade = ag.fadeOut or ag:CreateAnimation("Alpha")
    ag.fadeOut = fade
    fade:SetFromAlpha(startAlpha)
    fade:SetToAlpha(endAlpha)
    fade:SetDuration(duration)
    fade:SetSmoothing("OUT")

    ag:SetScript("OnFinished", function()
        frame:SetAlpha(endAlpha)
        if endAlpha == 0 then
            frame:Hide()
        end
    end)

    ag:Play()
end

-- Table utilities
-- Deep copy of plain data tables. Cycle-safe (shared/self references are
-- preserved) and the metatable is SHARED, not cloned: cloning it duplicated
-- __index tables/functions and could not be correct for them anyway.
function Util.DeepCopy(orig, seen)
    if type(orig) ~= "table" then return orig end
    seen = seen or {}
    if seen[orig] then return seen[orig] end
    local copy = {}
    seen[orig] = copy
    for k, v in next, orig, nil do
        copy[Util.DeepCopy(k, seen)] = Util.DeepCopy(v, seen)
    end
    local mt = getmetatable(orig)
    if mt then setmetatable(copy, mt) end
    return copy
end

function Util.Merge(base, override)
    if type(base) ~= "table" or type(override) ~= "table" then
        return override
    end

    for k, v in pairs(override) do
        if type(v) == "table" and type(base[k]) == "table" then
            base[k] = Util.Merge(base[k], v)
        else
            base[k] = v
        end
    end

    return base
end

function Util.Count(tbl)
    local count = 0
    for _ in pairs(tbl) do
        count = count + 1
    end
    return count
end

function Util.Contains(tbl, value)
    for _, v in pairs(tbl) do
        if v == value then
            return true
        end
    end
    return false
end

-- Position utilities
function Util.GetScreenPosition(frame)
    local x, y = frame:GetCenter()
    local scale = frame:GetEffectiveScale()
    return x * scale, y * scale
end

function Util.PixelPerfect(value)
    local scale = UIParent:GetEffectiveScale()
    return math.floor(value / scale + 0.5) * scale
end

function Util.Scale(value)
    local db = JugoUI.db and JugoUI.db.profile
    local scale = db and db.general and db.general.scale or 1
    return value * scale
end

-- Unit utilities
function Util.GetUnitColor(unit)
    if not UnitExists(unit) then
        return 1, 1, 1
    end

    if UnitIsPlayer(unit) then
        local _, class = UnitClass(unit)
        return Util.GetClassColor(class)
    else
        local reaction = Util.Plain(UnitReaction(unit, "player"))  -- secret for enemies in arena
        if reaction then
            local color = JugoUI.Colors.reaction[reaction]
            if color then
                return unpack(color)
            end
        end
    end

    return 1, 1, 1
end

function Util.GetPowerColor(powerType)
    local color = JugoUI.Colors.power[powerType]
    if color then
        return unpack(color)
    end
    return 0.5, 0.5, 0.5
end

function Util.UnitIsTapped(unit)
    return not UnitPlayerControlled(unit) and UnitIsTapDenied(unit)
end

-- ============================================================
-- Secret-value safe helpers (12.0 "Midnight")
--
-- During raid encounters and Mythic+ runs, UnitHealth/UnitPower and
-- related APIs return "secret" values. Arithmetic, comparison, math.floor
-- or tostring on a secret raises a Lua error ("attempt to perform
-- arithmetic on ... a secret number value"). These helpers only route
-- values through APIs that accept secrets:
--   * StatusBar:SetValue / SetMinMaxValues
--   * string.format / Lua concatenation (produce secret strings)
--   * FontString:SetText                 (accepts secret strings)
-- and use issecretvalue() to branch when a real number is required
-- (e.g. computing a gradient colour or width).
-- ============================================================

-- True if the value cannot be used in Lua arithmetic/comparison.
function Util.IsSecret(value)
    if issecretvalue then
        return issecretvalue(value)
    end
    return false
end

-- True when a max value looks usable (> 0). A secret max means the unit
-- has a real value we simply can't read, so treat it as positive.
function Util.MaxIsPositive(max)
    if Util.IsSecret(max) then return true end
    return max ~= nil and max > 0
end

-- Returns the value if it is readable (not secret), else nil. Use for any value
-- that will be compared, used in arithmetic, or used as a TABLE KEY (auras'
-- spellId/duration/expirationTime/applications, cooldown start/duration, range
-- booleans, etc. are all secret in arenas / M+ / encounters).
function Util.Plain(v)
    if v == nil or Util.IsSecret(v) then return nil end
    return v
end

-- Flat (ElvUI/Action-bar) style toggle. When on, icon elements use a black 1px
-- border + dark bg to match the action bars; when off they keep the themed look.
-- Returns the border colour (r,g,b,a) to use for an icon-ish frame.
function Util.IsFlat()
    local g = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.general
    if g and g.flatStyle ~= nil then return g.flatStyle end
    return true -- default on (user chose "Standard an")
end

function Util.IconBorderColor()
    if Util.IsFlat() then
        local r = Util.Surface.ring            -- the cell ring (action-bar look)
        return r[1], r[2], r[3], r[4]
    end
    local r, g, b = Util.GetThemeColor()
    return r, g, b, 0.9
end

-- 12.0.7 secret-safe helpers --------------------------------------------------
-- C_Spell.IsSpellImportant returns a SECRET boolean: the game flags which spells
-- are "important" without letting addons read the result. Hand it straight to
-- SetAlphaFromBoolean so important auras show and the rest stay invisible --
-- this is the only way to surface important enemy spells now that filtering by
-- spellID is blocked. Returns nil where the API doesn't exist (Classic / <12.0.7).
function Util.IsSpellImportant(spellID)
    if spellID and C_Spell and C_Spell.IsSpellImportant then
        local ok, v = pcall(C_Spell.IsSpellImportant, spellID)
        if ok then return v end
    end
    return nil
end

-- Set a region's alpha from a value that may be a secret boolean. Number -> plain
-- SetAlpha; secret/boolean -> SetAlphaFromBoolean (12.0.7). Falls back to a plain
-- 0/1 alpha on older clients (treats an unreadable secret as visible).
function Util.SetAlphaFromBoolean(region, value)
    if not region then return end
    if type(value) == "number" then
        region:SetAlpha(value)
    elseif region.SetAlphaFromBoolean then
        region:SetAlphaFromBoolean(value)
    else
        region:SetAlpha((value or Util.IsSecret(value)) and 1 or 0)
    end
end

-- Fill a StatusBar from a current/max pair that may be secret. Both
-- SetMinMaxValues and SetValue accept secrets, so no fraction is computed.
-- `smooth` lets the engine ease the bar to the new value (Enum.StatusBarInterpolation, 11.0+).
-- That happens on the engine side, so it works with secret values too; clients without the
-- enum simply set the value.
function Util.SetBarValue(bar, current, max, smooth)
    if not bar then return end
    bar:SetMinMaxValues(0, max or 1)
    local interp = smooth and Enum and Enum.StatusBarInterpolation
        and Enum.StatusBarInterpolation.ExponentialEaseOut
    if interp then
        bar:SetValue(current or 0, interp)
    else
        bar:SetValue(current or 0)
    end
end

-- Setting "smoothBars" (Allgemein): default on.
function Util.SmoothBars()
    local g = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.general
    return not (g and g.smoothBars == false)
end

-- Smooth only while the bar keeps showing the same unit: after a target switch the bar jumps
-- to the new value instead of sliding there from the old unit's health. The GUID can be secret
-- (enemies in restricted content); then there is nothing to compare and the value is set directly.
function Util.SmoothFor(frame, key, unit)
    local guid = unit and UnitGUID and Util.Plain(UnitGUID(unit))
    local same = guid ~= nil and frame[key] == guid
    frame[key] = guid
    return same and Util.SmoothBars()
end

-- Scale a Cooldown's built-in countdown numbers to the icon size. Without this
-- the default font is far too large for small aura icons and the numbers from
-- neighbouring icons overlap into an unreadable mess.
function Util.StyleCooldownText(cd, size)
    if not cd or not cd.GetCountdownFontString then return end
    local ok, fs = pcall(cd.GetCountdownFontString, cd)
    if ok and fs then
        fs:SetFont((JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF", math.max(9, math.floor((size or 24) * 0.46)), "OUTLINE")
        fs:ClearAllPoints()
        fs:SetPoint("CENTER", 0, 0)
    end
end

-- Hide a Blizzard frame REVERSIBLY: park it under a hidden parent instead of
-- unregistering its events / replacing its scripts (which cannot be undone).
-- Safe to call again (e.g. after a loading screen); a frame Blizzard re-parented
-- in the meantime is parked again. Returns false when the frame is protected
-- and we are in combat -- the caller retries after combat.
local parkedFrames = setmetatable({}, { __mode = "k" })
local frameHider

function Util.HideBlizzardFrame(frame)
    if not (frame and frame.SetParent) then return false end
    if not frameHider then
        frameHider = CreateFrame("Frame")
        frameHider:Hide()
    end
    local state = parkedFrames[frame]
    if state and frame:GetParent() == frameHider then return true end
    if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then return false end
    if not state then
        state = { parent = frame:GetParent() }
        parkedFrames[frame] = state
    end
    local ok = pcall(frame.SetParent, frame, frameHider)
    if not ok and parkedFrames[frame] == state and frame:GetParent() ~= frameHider then
        parkedFrames[frame] = nil
    end
    return ok
end

-- Undo HideBlizzardFrame. A frame that was never hidden by us is left alone.
function Util.RestoreBlizzardFrame(frame)
    local state = frame and parkedFrames[frame]
    if not state then return true end
    if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then return false end
    if pcall(frame.SetParent, frame, state.parent or UIParent) then
        parkedFrames[frame] = nil
        return true
    end
    return false
end

function Util.IsBlizzardFrameHidden(frame)
    return frame ~= nil and parkedFrames[frame] ~= nil
end

-- Drive a Cooldown swipe + countdown from a live aura's DurationObject. This is
-- the ONLY way to show an aura timer in combat: expirationTime/duration are
-- secret values there (can't be subtracted or string.format'd), but the
-- DurationObject from C_UnitAuras.GetAuraDuration carries the timing internally
-- and Cooldown:SetCooldownFromDurationObject renders it for us. auraInstanceID
-- is NeverSecret, so it's safe to pass through.
-- Returns true if a timed duration was applied, false for permanent/no-duration.
function Util.SetAuraCooldown(cd, unit, auraInstanceID)
    if not cd then return false end
    if auraInstanceID and C_UnitAuras and C_UnitAuras.GetAuraDuration
       and cd.SetCooldownFromDurationObject then
        local dur = C_UnitAuras.GetAuraDuration(unit, auraInstanceID)
        if dur then
            cd:SetCooldownFromDurationObject(dur)
            cd:Show()
            return true
        end
    end
    if cd.Clear then cd:Clear() end
    cd:Hide()
    return false
end

-- Returns current/max as a 0..1 fraction, or nil when either value is
-- secret (and so unusable in Lua arithmetic). Callers fall back to a flat
-- colour / hidden overlay when this returns nil.
function Util.SafeFraction(current, max)
    if Util.IsSecret(current) or Util.IsSecret(max) then
        return nil
    end
    if not max or max <= 0 then
        return 0
    end
    return current / max
end

-- "87%" health text, safe with secret values. Prefers the 12.0
-- UnitHealthPercent API + ScaleTo100 curve; the result (secret or not) is
-- only ever passed to string.format -> SetText, which is permitted.
function Util.HealthPercentText(unit)
    if UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
        return string.format("%d%%", UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
    end
    local frac = Util.SafeFraction(UnitHealth(unit), UnitHealthMax(unit))
    if not frac then return "" end
    return string.format("%d%%", frac * 100)
end

-- "87%" power text, same approach.
function Util.PowerPercentText(unit, powerType)
    if UnitPowerPercent and CurveConstants and CurveConstants.ScaleTo100 then
        return string.format("%d%%", UnitPowerPercent(unit, powerType, false, CurveConstants.ScaleTo100))
    end
    local frac = Util.SafeFraction(UnitPower(unit, powerType), UnitPowerMax(unit, powerType))
    if not frac then return "" end
    return string.format("%d%%", frac * 100)
end

-- "351K / 351K" current/max text. Abbreviates real numbers; when secret,
-- falls back to a raw (secret) concatenation -- still safe to SetText.
function Util.HealthValueText(unit)
    local cur, max = UnitHealth(unit), UnitHealthMax(unit)
    if Util.IsSecret(cur) or Util.IsSecret(max) then
        return cur .. " / " .. max
    end
    return Util.FormatNumber(cur) .. " / " .. Util.FormatNumber(max)
end

-- "1.2K / 5.0K" power text, same idea.
function Util.PowerValueText(unit, powerType)
    local cur, max = UnitPower(unit, powerType), UnitPowerMax(unit, powerType)
    if Util.IsSecret(cur) or Util.IsSecret(max) then
        return cur .. " / " .. max
    end
    return Util.FormatNumber(cur) .. " / " .. Util.FormatNumber(max)
end

-- Combat utilities
function Util.IsInCombat()
    return InCombatLockdown() or UnitAffectingCombat("player")
end

-- True while addon combat-log access is forbidden (active boss encounter or
-- Mythic+ run in 12.0). Calling RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
-- in that state triggers ADDON_ACTION_FORBIDDEN, so callers should only
-- (un)register the event based on this check.
function Util.CombatLogRestricted()
    -- In Midnight, registering COMBAT_LOG_EVENT_UNFILTERED is forbidden in
    -- instanced content (arenas / BGs / dungeons / raids). Trying to be clever
    -- about WHICH instances kept slipping (Solo Shuffle, zone-in/transition
    -- windows where IsInInstance() is briefly stale), so we treat ANY instance
    -- as restricted: the combat log is only ever registered in the OPEN WORLD,
    -- where it is always allowed. This guarantees no ADDON_ACTION_FORBIDDEN.
    if IsInInstance() then
        return true
    end
    if IsEncounterInProgress and IsEncounterInProgress() then
        return true
    end
    return false
end

function Util.SecureCall(func, ...)
    if InCombatLockdown() then
        return false
    end
    func(...)
    return true
end

-- Run fn now, or -- when protected frames are locked down -- right after combat
-- ends. `key` coalesces repeated requests (the latest fn wins) and the queue
-- runs whether or not the asking module is still enabled, so a teardown that
-- was requested in combat is not lost. Returns true when fn ran immediately.
local combatQueue, combatKeys, combatFrame = {}, {}, nil

function Util.AfterCombat(key, fn)
    if not InCombatLockdown() then
        fn()
        return true
    end
    if combatKeys[key] then
        combatQueue[combatKeys[key]].fn = fn
        return false
    end
    combatQueue[#combatQueue + 1] = { key = key, fn = fn }
    combatKeys[key] = #combatQueue
    if not combatFrame then
        combatFrame = CreateFrame("Frame")
        combatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        combatFrame:SetScript("OnEvent", function()
            local queue = combatQueue
            combatQueue, combatKeys = {}, {}
            for _, entry in ipairs(queue) do
                local ok, err = pcall(entry.fn)
                if not ok then
                    local handler = geterrorhandler()
                    if handler then handler(("AfterCombat %s failed: %s"):format(tostring(entry.key), tostring(err))) end
                end
            end
        end)
    end
    return false
end

-- Debug utilities
function Util.Debug(...)
    if JugoUI.DEBUG then
        print("|cff00ff00JugoUI Debug:|r", ...)
    end
end

function Util.Print(...)
    -- Auto-translate string arguments (German -> active language) so module
    -- chat messages are localized without touching every call site.
    local n = select("#", ...)
    if JugoUI.T and n > 0 then
        local args = { ... }
        for i = 1, n do
            if type(args[i]) == "string" then args[i] = JugoUI.T(args[i]) end
        end
        print("|cff00ff00JugoUI:|r", unpack(args, 1, n))
        return
    end
    print("|cff00ff00JugoUI:|r", ...)
end

function Util.Error(...)
    print("|cffff0000JugoUI Error:|r", ...)
end

-- Version-safe gradient setter (works on both Retail and Classic)
function Util.SetGradient(texture, orientation, r1, g1, b1, a1, r2, g2, b2, a2)
    if not texture then return end

    local success = pcall(function()
        if CreateColor and texture.SetGradient then
            -- Modern Retail API (10.0+)
            texture:SetGradient(orientation, CreateColor(r1, g1, b1, a1 or 1), CreateColor(r2, g2, b2, a2 or 1))
        elseif texture.SetGradientAlpha then
            -- Classic API
            texture:SetGradientAlpha(orientation, r1, g1, b1, a1 or 1, r2, g2, b2, a2 or 1)
        end
    end)

    return success
end

-- ============================================
-- BEAUTIFUL UI COMPONENTS
-- ============================================

-- Create a glowing border around a frame
function Util.CreateGlowBorder(frame, size, r, g, b, a)
    size = size or 4
    r = r or 0
    g = g or 0.8
    b = b or 0.4
    a = a or 0.6

    local glow = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    glow:SetPoint("TOPLEFT", -size, size)
    glow:SetPoint("BOTTOMRIGHT", size, -size)
    glow:SetFrameLevel(math.max(1, frame:GetFrameLevel() - 1))
    glow:SetBackdrop({
        edgeFile = "Interface\\AddOns\\JugoUI\\Textures\\Glow",
        edgeSize = size + 2,
    })
    glow:SetBackdropBorderColor(r, g, b, a)

    frame.glowBorder = glow
    return glow
end

-- Create an inner shadow effect
function Util.CreateInnerShadow(frame, size)
    size = size or 8

    -- Top shadow
    local top = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    top:SetPoint("TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", 0, 0)
    top:SetHeight(size)
    top:SetTexture("Interface\\Buttons\\WHITE8X8")
    Util.SetGradient(top, "VERTICAL", 0, 0, 0, 0.4, 0, 0, 0, 0)

    -- Bottom shadow (lighter)
    local bottom = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    bottom:SetPoint("BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", 0, 0)
    bottom:SetHeight(size / 2)
    bottom:SetTexture("Interface\\Buttons\\WHITE8X8")
    Util.SetGradient(bottom, "VERTICAL", 0, 0, 0, 0, 0, 0, 0, 0.2)

    frame.innerShadow = {top = top, bottom = bottom}
    return frame.innerShadow
end

-- Create a sleek status bar with gradient and glow
function Util.CreateBeautifulBar(parent, width, height, r, g, b)
    r = r or 0.2
    g = g or 0.8
    b = b or 0.2

    local container = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    container:SetSize(width, height)

    -- Dark background with subtle gradient
    container:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = JugoUI.Px(1),
    })
    container:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
    container:SetBackdropBorderColor(0.1, 0.1, 0.15, 1)

    -- Status bar
    local bar = CreateFrame("StatusBar", nil, container)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(r, g, b)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    container.bar = bar

    -- Top highlight (glass effect)
    local highlight = bar:CreateTexture(nil, "OVERLAY", nil, 1)
    highlight:SetPoint("TOPLEFT", 0, 0)
    highlight:SetPoint("TOPRIGHT", 0, 0)
    highlight:SetHeight(height * 0.4)
    highlight:SetTexture("Interface\\Buttons\\WHITE8X8")
    Util.SetGradient(highlight, "VERTICAL", 1, 1, 1, 0.25, 1, 1, 1, 0)
    bar.highlight = highlight

    -- Bottom darken
    local darken = bar:CreateTexture(nil, "OVERLAY", nil, 1)
    darken:SetPoint("BOTTOMLEFT", 0, 0)
    darken:SetPoint("BOTTOMRIGHT", 0, 0)
    darken:SetHeight(height * 0.3)
    darken:SetTexture("Interface\\Buttons\\WHITE8X8")
    Util.SetGradient(darken, "VERTICAL", 0, 0, 0, 0, 0, 0, 0, 0.3)
    bar.darken = darken

    -- Spark effect at the end of the bar
    local spark = bar:CreateTexture(nil, "OVERLAY", nil, 2)
    spark:SetSize(4, height + 4)
    spark:SetPoint("RIGHT", bar:GetStatusBarTexture(), "RIGHT", 2, 0)
    spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    spark:SetBlendMode("ADD")
    spark:SetVertexColor(1, 1, 1, 0.5)
    bar.spark = spark

    container.SetBarValue = function(self, value)
        bar:SetValue(value)
    end

    container.SetBarColor = function(self, r, g, b)
        bar:SetStatusBarColor(r, g, b)
    end

    container.SetBarMinMax = function(self, min, max)
        bar:SetMinMaxValues(min, max)
    end

    return container
end

-- Create a beautiful panel/card with shadow
function Util.CreatePanel(parent, width, height, r, g, b, a)
    r = r or 0.03
    g = g or 0.03
    b = b or 0.05
    a = a or 0.98

    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetSize(width, height)

    -- Main backdrop
    panel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = JugoUI.Px(1),
    })
    panel:SetBackdropColor(r, g, b, a)
    panel:SetBackdropBorderColor(0.15, 0.15, 0.2, 1)

    -- Outer shadow
    Util.CreateShadow(panel, 4)

    -- Top accent line (theme colored)
    local accent = panel:CreateTexture(nil, "ARTWORK", nil, 2)
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(2)

    local tr, tg, tb = 0, 0.8, 0.4
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.theme then
        local t = JugoUI.db.profile.theme
        tr, tg, tb = t.r or 0, t.g or 0.8, t.b or 0.4
    end
    accent:SetColorTexture(tr, tg, tb, 0.8)
    panel.accent = accent

    return panel
end

-- Create a modern button
function Util.CreateButton(parent, width, height, text, onClick)
    local tr, tg, tb = 0, 0.8, 0.4
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.theme then
        local t = JugoUI.db.profile.theme
        tr, tg, tb = t.r or 0, t.g or 0.8, t.b or 0.4
    end

    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)
    btn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = JugoUI.Px(1),
    })
    btn:SetBackdropColor(0.08, 0.08, 0.12, 1)
    btn:SetBackdropBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)

    -- Text
    local label = btn:CreateFontString(nil, "OVERLAY")
    label:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
    label:SetPoint("CENTER")
    label:SetText(text or "Button")
    label:SetTextColor(0.9, 0.9, 0.9)
    btn.label = label

    -- Hover effect
    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(tr * 0.3, tg * 0.3, tb * 0.3, 1)
        self:SetBackdropBorderColor(tr, tg, tb, 1)
        label:SetTextColor(1, 1, 1)
    end)

    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(0.08, 0.08, 0.12, 1)
        self:SetBackdropBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)
        label:SetTextColor(0.9, 0.9, 0.9)
    end)

    -- Click effect
    btn:SetScript("OnMouseDown", function(self)
        self:SetBackdropColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)
    end)

    btn:SetScript("OnMouseUp", function(self)
        self:SetBackdropColor(tr * 0.3, tg * 0.3, tb * 0.3, 1)
        if onClick then onClick(self) end
    end)

    return btn
end

-- Create a pulsing glow animation
function Util.CreatePulseGlow(frame, r, g, b)
    r = r or 0
    g = g or 0.8
    b = b or 0.4

    local glow = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    glow:SetPoint("TOPLEFT", -8, 8)
    glow:SetPoint("BOTTOMRIGHT", 8, -8)
    glow:SetTexture("Interface\\Buttons\\WHITE8X8")
    glow:SetColorTexture(r, g, b, 0.3)
    glow:SetBlendMode("ADD")

    local ag = glow:CreateAnimationGroup()
    ag:SetLooping("REPEAT")

    local fadeIn = ag:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0.1)
    fadeIn:SetToAlpha(0.4)
    fadeIn:SetDuration(1)
    fadeIn:SetSmoothing("IN_OUT")
    fadeIn:SetOrder(1)

    local fadeOut = ag:CreateAnimation("Alpha")
    fadeOut:SetFromAlpha(0.4)
    fadeOut:SetToAlpha(0.1)
    fadeOut:SetDuration(1)
    fadeOut:SetSmoothing("IN_OUT")
    fadeOut:SetOrder(2)

    ag:Play()
    frame.pulseGlow = glow
    frame.pulseAnim = ag

    return glow
end

-- Create smooth animated bar
function Util.SmoothBar(bar)
    if not bar or bar.smoothed then return end
    bar.smoothed = true

    local targetValue = bar:GetValue()
    local currentValue = targetValue

    bar.SetValueSmooth = function(self, value)
        targetValue = value
    end

    bar:SetScript("OnUpdate", function(self, elapsed)
        if math.abs(currentValue - targetValue) > 0.001 then
            local diff = targetValue - currentValue
            currentValue = currentValue + diff * math.min(1, elapsed * 10)
            self:SetValue(currentValue)
        end
    end)
end

-- Apply beautiful styling to an existing frame
function Util.BeautifyFrame(frame, options)
    options = options or {}

    local tr, tg, tb = 0, 0.8, 0.4
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.theme then
        local t = JugoUI.db.profile.theme
        tr, tg, tb = t.r or 0, t.g or 0.8, t.b or 0.4
    end

    -- Add shadow
    if options.shadow ~= false then
        Util.CreateShadow(frame, options.shadowSize or 4)
    end

    -- Add glow border
    if options.glow then
        Util.CreateGlowBorder(frame, options.glowSize or 4, tr, tg, tb, options.glowAlpha or 0.4)
    end

    -- Update backdrop colors
    if frame.SetBackdropBorderColor then
        frame:SetBackdropBorderColor(tr * 0.7, tg * 0.7, tb * 0.7, 1)
    end
end
