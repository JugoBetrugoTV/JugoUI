-- JugoUI Private Auras
-- Surfaces Blizzard's PRIVATE auras (12.0): certain encounter auras (mostly in
-- M+/raids) are hidden from addons but the game will render them into an anchor
-- frame you register via C_UnitAuras.AddPrivateAuraAnchor. We never read the aura
-- (it stays private) -- Blizzard draws the icon + cooldown straight into our slot.
-- Player unit only (that's what private auras are for).

local ADDON_NAME, JugoUI = ...

local PA = {}
JugoUI.PrivateAuras = PA

local NUM_SLOTS = 4
local defaults = { enabled = true, size = 32, spacing = 4 }

function PA:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.privateauras then
        local v = JugoUI.db.profile.privateauras[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

function PA:SetSetting(key, value)
    if JugoUI.db and JugoUI.db.profile then
        JugoUI.db.profile.privateauras = JugoUI.db.profile.privateauras or {}
        JugoUI.db.profile.privateauras[key] = value
    end
end

-- ---- UI ---------------------------------------------------------------------
function PA:CreateUI()
    if self.container then return self.container end
    local size = self:GetSetting("size")
    local sp = self:GetSetting("spacing")

    local c = CreateFrame("Frame", "JugoUI_PrivateAuras", UIParent)
    c:SetSize(NUM_SLOTS * (size + sp) - sp, size)
    local pos = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.privateauras
                and JugoUI.db.profile.privateauras.position
    if pos and pos.point then
        c:SetPoint(pos.point, UIParent, pos.point, pos.x or 0, pos.y or 0)
    else
        c:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
    end
    c:SetMovable(true)
    c:EnableMouse(false)
    c:RegisterForDrag("LeftButton")
    c:SetScript("OnDragStart", function(s) if PA.unlocked then s:StartMoving() end end)
    c:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local point, _, _, x, y = s:GetPoint()
        PA:SetSetting("position", { point = point, x = x, y = y })
    end)

    c.slots = {}
    for i = 1, NUM_SLOTS do
        local slot = CreateFrame("Frame", nil, c)
        slot:SetSize(size, size)
        slot:SetPoint("LEFT", c, "LEFT", (i - 1) * (size + sp), 0)
        c.slots[i] = slot
    end
    self.container = c
    return c
end

-- ---- Private aura anchors ---------------------------------------------------
function PA:RemoveAnchors()
    if self.anchorIDs then
        for _, id in pairs(self.anchorIDs) do
            pcall(C_UnitAuras.RemovePrivateAuraAnchor, id)
        end
    end
    self.anchorIDs = {}
end

function PA:RegisterAnchors()
    if not (C_UnitAuras and C_UnitAuras.AddPrivateAuraAnchor) then return end
    if self:GetSetting("enabled") == false then self:RemoveAnchors(); return end
    if not self.container then return end
    self:RemoveAnchors()
    local size = self:GetSetting("size")
    for i = 1, NUM_SLOTS do
        local slot = self.container.slots[i]
        local data = {
            unitToken = "player",
            auraIndex = i,
            showCountdownFrame = true,
            showCountdownNumbers = true,
            iconInfo = {
                iconWidth = size,
                iconHeight = size,
                iconAnchor = {
                    relativeTo = slot, point = "CENTER",
                    relativePoint = "CENTER", offsetX = 0, offsetY = 0,
                },
            },
            durationAnchor = {
                relativeTo = slot, point = "BOTTOM",
                relativePoint = "BOTTOM", offsetX = 0, offsetY = 0,
            },
        }
        local ok, id = pcall(C_UnitAuras.AddPrivateAuraAnchor, data)
        if ok and id then self.anchorIDs[i] = id end
    end
end

-- ---- Lock / unlock (config) -------------------------------------------------
function PA:Unlock()
    self:CreateUI()
    self.unlocked = true
    self.container:EnableMouse(true)
    if not self.container.unlockTex then
        local t = self.container:CreateTexture(nil, "OVERLAY")
        t:SetAllPoints()
        t:SetColorTexture(0.2, 0.6, 1, 0.3)
        local label = self.container:CreateFontString(nil, "OVERLAY")
        label:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
        label:SetPoint("CENTER")
        label:SetText("Private Auras")
        self.container.unlockTex = t
        self.container.unlockLabel = label
    end
    self.container.unlockTex:Show()
    self.container.unlockLabel:Show()
    print((JugoUI.T or function(s) return s end)("|cff00ff00JugoUI:|r Private-Auras-Anker entsperrt - ziehen zum Verschieben."))
end

function PA:Lock()
    self.unlocked = false
    if self.container then
        self.container:EnableMouse(false)
        if self.container.unlockTex then self.container.unlockTex:Hide() end
        if self.container.unlockLabel then self.container.unlockLabel:Hide() end
    end
end

function PA:ApplySettings()
    if not self.container then return end
    local size = self:GetSetting("size")
    local sp = self:GetSetting("spacing")
    self.container:SetSize(NUM_SLOTS * (size + sp) - sp, size)
    for i, slot in ipairs(self.container.slots) do
        slot:SetSize(size, size)
        slot:ClearAllPoints()
        slot:SetPoint("LEFT", self.container, "LEFT", (i - 1) * (size + sp), 0)
    end
    self:RegisterAnchors()
end

function PA:Initialize()
    if self.initialized then return end
    if not (C_UnitAuras and C_UnitAuras.AddPrivateAuraAnchor) then return end  -- API missing
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    self:CreateUI()
    self:RegisterAnchors()

    -- Re-assert anchors after zoning (cheap, remove-then-add).
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function() PA:RegisterAnchors() end)
    self.eventFrame = f
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function() PA:Initialize() end)
end)
