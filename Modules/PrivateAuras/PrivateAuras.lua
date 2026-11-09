-- JugoUI Private Auras
-- Surfaces Blizzard's PRIVATE auras (12.0): certain encounter auras (mostly in
-- M+/raids) are hidden from addons, but the game renders them into an anchor you
-- register via C_UnitAuras.AddPrivateAuraAnchor. We never read the aura (it stays
-- private) -- Blizzard draws icon + cooldown straight into our slot.
-- Player unit only (that is what private auras are for).

local ADDON_NAME, JugoUI = ...

local PA = JugoUI.Core:CreateModule("PrivateAuras", true)
JugoUI.PrivateAuras = PA

PA.defaults = { enabled = true, size = 32, spacing = 4 }

local NUM_SLOTS = 4
local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"

local function HasAPI()
    return C_UnitAuras and C_UnitAuras.AddPrivateAuraAnchor and true or false
end

-- ---- container ------------------------------------------------------------------
function PA:Layout()
    local c = self.container
    if not c then return end
    local size, spacing = self:GetSetting("size"), self:GetSetting("spacing")
    c:SetSize(NUM_SLOTS * (size + spacing) - spacing, size)
    for i, slot in ipairs(c.slots) do
        slot:SetSize(size, size)
        slot:ClearAllPoints()
        slot:SetPoint("LEFT", c, "LEFT", (i - 1) * (size + spacing), 0)
    end
end

function PA:Build()
    if self.container then return self.container end

    local c = CreateFrame("Frame", "JugoUI_PrivateAuras", UIParent)
    local pos = self:GetSetting("position")
    if type(pos) == "table" and pos.point then
        c:SetPoint(pos.point, UIParent, pos.point, pos.x or 0, pos.y or 0)
    else
        c:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
    end
    c:SetMovable(true)
    c:EnableMouse(false)
    c:RegisterForDrag("LeftButton")
    c:SetScript("OnDragStart", function(frame)
        if self.unlocked then frame:StartMoving() end
    end)
    c:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, _, x, y = frame:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        self:SetSetting("position", { point = point, x = x, y = y })
    end)

    c.slots = {}
    for i = 1, NUM_SLOTS do c.slots[i] = CreateFrame("Frame", nil, c) end
    self.container = c
    self:Layout()
    return c
end

-- ---- anchors ---------------------------------------------------------------------------
function PA:RemoveAnchors()
    for _, id in pairs(self.anchorIDs or {}) do
        pcall(C_UnitAuras.RemovePrivateAuraAnchor, id)
    end
    self.anchorIDs = {}
end

-- Remove-then-add: cheap, and it re-asserts the anchors after zoning.
function PA:RegisterAnchors()
    self:RemoveAnchors()
    if not (self.active and self.container and HasAPI()) then return end
    local size = self:GetSetting("size")
    for i, slot in ipairs(self.container.slots) do
        local ok, id = pcall(C_UnitAuras.AddPrivateAuraAnchor, {
            unitToken = "player",
            auraIndex = i,
            showCountdownFrame = true,
            showCountdownNumbers = true,
            iconInfo = {
                iconWidth = size,
                iconHeight = size,
                iconAnchor = { relativeTo = slot, point = "CENTER", relativePoint = "CENTER", offsetX = 0, offsetY = 0 },
            },
            durationAnchor = { relativeTo = slot, point = "BOTTOM", relativePoint = "BOTTOM", offsetX = 0, offsetY = 0 },
        })
        if ok and id then self.anchorIDs[i] = id end
    end
end

-- ---- lock / unlock (config) ------------------------------------------------------------
function PA:Unlock()
    self:Build()
    self.unlocked = true
    local c = self.container
    c:Show()
    c:EnableMouse(true)
    if not c.unlockTex then
        c.unlockTex = c:CreateTexture(nil, "OVERLAY")
        c.unlockTex:SetAllPoints()
        c.unlockTex:SetColorTexture(0.2, 0.6, 1, 0.3)
        c.unlockLabel = c:CreateFontString(nil, "OVERLAY")
        c.unlockLabel:SetFont(FONT, 12, "OUTLINE")
        c.unlockLabel:SetPoint("CENTER")
        c.unlockLabel:SetText("Private Auras")
    end
    c.unlockTex:Show()
    c.unlockLabel:Show()
    JugoUI.Util.Print("Private-Auras-Anker entsperrt - ziehen zum Verschieben.")
end

function PA:Lock()
    self.unlocked = false
    local c = self.container
    if not c then return end
    c:EnableMouse(false)
    if c.unlockTex then c.unlockTex:Hide() end
    if c.unlockLabel then c.unlockLabel:Hide() end
    if not self.active then c:Hide() end
end

-- ---- lifecycle -----------------------------------------------------------------------------
function PA:OnEnable()
    if not HasAPI() then return end             -- API missing on this client
    self.active = true
    self:Build():Show()
    self:Layout()
    self:RegisterAnchors()
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "RegisterAnchors")
end

function PA:OnDisable()
    self.active = false
    self:RemoveAnchors()
    if self.container and not self.unlocked then self.container:Hide() end
end

function PA:OnUpdate()
    if self.active then
        self:Layout()
        self:RegisterAnchors()
    end
end

-- Called by the config widgets.
function PA:ApplySettings()
    local wasActive = self.active
    -- A fresh enable already laid out and registered; only a running module re-reads.
    if self:Sync() and wasActive and self.active then
        self:Layout()
        self:RegisterAnchors()
    end
end
