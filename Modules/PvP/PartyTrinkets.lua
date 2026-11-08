-- JugoUI Party Trinkets
-- Shows YOUR teammates' PvP-trinket / CC-break status as a small icon row
-- under the player frame -- you instantly see who can still break CC.
-- Friendly spellcasts are NOT secret, so detection is exact even in arena.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local PartyTrinkets = {}
JugoUI.PartyTrinkets = PartyTrinkets

local MEDALLION_ICON = 1322720 -- Gladiator's Medallion ability icon

-- spellID -> cooldown (PvP-Trinkets + common CC-break racials)
local TRINKETS = {
    [208683] = 120, -- Gladiator's Medallion (PvP talent)
    [336126] = 120, -- Gladiator's Medallion (legacy DPS/Healer)
    [336135] = 120, -- Gladiator's Medallion (legacy Tank)
    [42292]  = 120, -- PvP Trinket (legacy)
    [195710] = 180, -- Honorable Medallion
    [7744]   = 120, -- Will of the Forsaken
    [59752]  = 180, -- Will to Survive (Human)
    [20594]  = 120, -- Stoneform
}

local defaults = { enabled = true, size = 24 }

PartyTrinkets.icons = {} -- [partyIndex] = icon frame

function PartyTrinkets:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.partytrinkets then
        local v = JugoUI.db.profile.partytrinkets[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

local function GetPlayerFrame()
    return JugoUI.UnitFrames and JugoUI.UnitFrames.frames and JugoUI.UnitFrames.frames.player
end

function PartyTrinkets:GetIcon(i)
    if self.icons[i] then return self.icons[i] end
    local pf = GetPlayerFrame()
    if not pf then return nil end
    local size = self:GetSetting("size")

    local f = CreateFrame("Frame", "JugoUI_PartyTrinket" .. i, pf, "BackdropTemplate")
    f:SetSize(size, size)
    f:SetPoint("TOPLEFT", pf, "BOTTOMLEFT", (i - 1) * (size + 4), -6)
    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    f:SetBackdropColor(0.03, 0.03, 0.05, 0.95)
    f:SetBackdropBorderColor(0, 0, 0, 0.9)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture(MEDALLION_ICON)
    f.icon = icon

    local cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    cd:SetAllPoints(icon)
    cd:SetDrawEdge(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    Util.StyleCooldownText(cd, size)
    f.cd = cd

    f:Hide()
    self.icons[i] = f
    return f
end

function PartyTrinkets:UpdateRoster()
    -- PvP tool: only show in actual PvP content (arena / battleground). In PvE /
    -- M+ / open world these PvP-medallion icons are just clutter.
    local _, it = IsInInstance()
    local pvp = (it == "arena" or it == "pvp")
    for i = 1, 4 do
        local f = self:GetIcon(i)
        if f then
            local unit = "party" .. i
            if pvp and self:GetSetting("enabled") ~= false and UnitExists(unit) then
                -- class-colored border so you know whose trinket it is
                local _, class = UnitClass(unit)
                local c = class and JugoUI.Util.ClassColorTable(class)
                if c then
                    f:SetBackdropBorderColor(c.r, c.g, c.b, 0.95)
                else
                    f:SetBackdropBorderColor(0, 0, 0, 0.9)
                end
                f:Show()
            else
                f:Hide()
            end
        end
    end
end

function PartyTrinkets:OnSpellcast(unit, spellID)
    local i = tonumber(unit and unit:match("^party(%d)$"))
    if not i then return end
    local sid = Util.Plain(spellID) -- friendly casts are readable, but be safe
    local cdTime = sid and TRINKETS[sid]
    if not cdTime then return end
    local f = self:GetIcon(i)
    if not f then return end
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(sid)
    if tex and not Util.IsSecret(tex) then f.icon:SetTexture(tex) end
    f.cd:SetCooldown(GetTime(), cdTime)
end

function PartyTrinkets:ApplySettings()
    local size = self:GetSetting("size")
    for i, f in pairs(self.icons) do
        f:SetSize(size, size)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", GetPlayerFrame(), "BOTTOMLEFT", (i - 1) * (size + 4), -6)
        Util.StyleCooldownText(f.cd, size)
    end
    self:UpdateRoster()
end

function PartyTrinkets:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile and GetPlayerFrame()) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    if self:GetSetting("enabled") == false then return end

    local f = CreateFrame("Frame")
    f:RegisterEvent("GROUP_ROSTER_UPDATE")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    -- RegisterUnitEvent only supports two units -> global event, filter party
    f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    f:SetScript("OnEvent", function(_, event, unit, _, spellID)
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if type(unit) == "string" and unit:match("^party%d$") then
                PartyTrinkets:OnSpellcast(unit, spellID)
            end
        else
            PartyTrinkets:UpdateRoster()
        end
    end)
    self.eventFrame = f
    self:UpdateRoster()
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1.3, function() PartyTrinkets:Initialize() end)
end)
