-- JugoUI Defensive / Immunity Tracker
-- Warns when target/focus pops a major defensive or immunity (don't waste burst).
-- Secret-safe: uses Blizzard's "HELPFUL|BIG_DEFENSIVE" aura filter so we never
-- need the secret spellId to know it's a big defensive. When the spellId IS
-- readable (world/BG) we color-code immunities.

local ADDON_NAME, JugoUI = ...
-- 12.1: aura queries throw when restricted -> pcall-wrapped proxy (Core/Utilities.lua)
local C_UnitAuras = JugoUI.SafeAuras
local Util = JugoUI.Util

local Immunities = {}
JugoUI.Immunities = Immunities

-- Color-coding (used only when spellId is readable).
local MAGIC_IMMUNITIES = {
    [31224]=true, [204018]=true, [48707]=true, [212295]=true, [47585]=true,
    [213602]=true, [204336]=true,
}
local TOTAL_IMMUNITIES = {
    [642]=true, [45438]=true, [186265]=true, [196555]=true, [1022]=true,
}

local UNITS = { "target", "focus" }

local defaults = {
    enabled = true,
    size = 34,
}

Immunities.frames = {}

local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

function Immunities:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.immunities then
        local v = JugoUI.db.profile.immunities[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

function Immunities:CreateFrame(unit)
    local size = self:GetSetting("size")
    local tr, tg, tb = GetThemeColor()

    -- ANCHORED to the unit frame (left side; trinket sits on the right) --
    -- arena info belongs at the frame, not floating around the screen.
    local uf = JugoUI.UnitFrames and JugoUI.UnitFrames.frames and JugoUI.UnitFrames.frames[unit]
    local frame = CreateFrame("Frame", "JugoUI_Immunity_" .. unit, uf or UIParent, "BackdropTemplate")
    frame:SetSize(size, size)
    frame:SetFrameStrata("MEDIUM")
    frame.unit = unit
    if uf then
        frame:SetPoint("RIGHT", uf, "LEFT", -6, 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, -190)
    end

    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    frame:SetBackdropColor(0.03, 0.03, 0.05, 0.9)
    frame:SetBackdropBorderColor(tr, tg, tb, 1)
    Util.CreateShadow(frame, 4)

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.icon = icon

    local cd = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    cd:SetAllPoints(icon)
    cd:SetDrawEdge(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(cd, size)
    frame.cd = cd

    frame:Hide()
    self.frames[unit] = frame
    return frame
end

-- Find the most relevant big defensive / immunity on a unit. Secret-safe.
function Immunities:GetDefensive(unit)
    if not UnitExists(unit) then return nil end
    -- Enemies only -- this is a "don't waste burst" warning, not a PvE readout.
    if not UnitCanAttack("player", unit) then return nil end
    if not (C_UnitAuras and C_UnitAuras.GetUnitAuras) then return nil end

    -- Prefer the strongest (BIG_DEFENSIVE first, then EXTERNAL_DEFENSIVE).
    for _, filter in ipairs({ "HELPFUL|BIG_DEFENSIVE", "HELPFUL|EXTERNAL_DEFENSIVE" }) do
        local auras = C_UnitAuras.GetUnitAuras(unit, filter)
        if auras and auras[1] then
            local a = auras[1]
            return {
                icon = a.icon,
                auraInstanceID = a.auraInstanceID,
                spellID = Util.Plain(a.spellId),
            }
        end
    end
    return nil
end

function Immunities:UpdateFrame(unit)
    local frame = self.frames[unit]
    if not frame then return end
    if self.unlocked then return end
    if self:GetSetting("enabled") == false then frame:Hide(); return end

    local def = self:GetDefensive(unit)
    if def then
        frame.icon:SetTexture(def.icon)
        Util.SetAuraCooldown(frame.cd, unit, def.auraInstanceID)

        -- Color the border when the spell is a known immunity (readable only).
        if def.spellID and TOTAL_IMMUNITIES[def.spellID] then
            frame:SetBackdropBorderColor(1, 1, 1, 1)          -- total immunity
        elseif def.spellID and MAGIC_IMMUNITIES[def.spellID] then
            frame:SetBackdropBorderColor(0.2, 0.9, 0.4, 1)    -- magic immunity
        else
            frame:SetBackdropBorderColor(0.95, 0.55, 0.15, 1) -- generic defensive
        end
        frame:Show()
    else
        if frame.cd.Clear then frame.cd:Clear() end
        frame:Hide()
    end
end

function Immunities:UpdateAll()
    for _, unit in ipairs(UNITS) do self:UpdateFrame(unit) end
end

function Immunities:ApplySettings()
    local size = self:GetSetting("size")
    for _, unit in ipairs(UNITS) do
        local f = self.frames[unit]
        if f then f:SetSize(size, size) end
    end
    if self.unlocked then return end
    self:UpdateAll()
end

-- Anchored to the unit frames -> nothing to move.
function Immunities:Unlock()
    print("|cff00cc66JugoUI:|r Immunity-Tracker ist am Target-/Focus-Frame fixiert (nicht verschiebbar).")
end

function Immunities:Lock()
    self:UpdateAll()
end

function Immunities:Initialize()
    if self.initialized then return end
    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    if self:GetSetting("enabled") == false then return end

    for _, unit in ipairs(UNITS) do self:CreateFrame(unit) end

    local f = CreateFrame("Frame")
    f:RegisterEvent("UNIT_AURA")
    f:RegisterEvent("PLAYER_TARGET_CHANGED")
    f:RegisterEvent("PLAYER_FOCUS_CHANGED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(_, event, arg1)
        if event == "UNIT_AURA" then
            if arg1 == "target" or arg1 == "focus" then Immunities:UpdateFrame(arg1) end
        elseif event == "PLAYER_TARGET_CHANGED" then
            Immunities:UpdateFrame("target")
        elseif event == "PLAYER_FOCUS_CHANGED" then
            Immunities:UpdateFrame("focus")
        else
            Immunities:UpdateAll()
        end
    end)
    self.eventFrame = f
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function() Immunities:Initialize() end)
end)
