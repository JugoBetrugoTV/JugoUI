-- JugoUI Bags -- skins Blizzard's container frames: dark panel, glass slot
-- buttons, quality glow, item level on equipment and a junk coin. We restyle the
-- stock frames (never replace them), so sorting, splitting and the bank keep
-- working. Switching the module off removes the skin again.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local Bags = JugoUI.Core:CreateModule("Bags", true)
JugoUI.Bags = Bags

Bags.defaults = {
    enabled = true,
    scale = 100,
    alpha = 100,
    qualityBorder = true,
    showItemLevel = true,
    showJunk = true,
    autoSort = false,
    -- oneBag has no default on purpose: while it is unset we never touch
    -- Blizzard's "combine bags" setting.
}

local WHITE = "Interface\\Buttons\\WHITE8X8"
local NUM_FRAMES = NUM_TOTAL_BAG_FRAMES or 13
local REFRESH_DELAY = 0.1

local function Textures()
    return (JugoUI.Media and JugoUI.Media.textures) or {}
end

local function QualityColor(quality)
    local fn = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor
    if fn then return fn(quality) end
end

local function ItemInfoInstant(link)
    local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    return fn(link)
end

local function EachContainer(fn)
    if _G.ContainerFrameCombinedBags then fn(_G.ContainerFrameCombinedBags) end
    for i = 1, NUM_FRAMES do
        local cf = _G["ContainerFrame" .. i]
        if cf then fn(cf) end
    end
end

-- Calls fn(button, bagID, slotID) for every item button of a container.
local function EachButton(frame, fn)
    if frame.EnumerateValidItems then
        for _, button in frame:EnumerateValidItems() do
            fn(button, button.GetBagID and button:GetBagID(), button.GetID and button:GetID())
        end
    elseif frame.Items then
        for _, button in ipairs(frame.Items) do
            fn(button, button.GetBagID and button:GetBagID(), button.GetID and button:GetID())
        end
    else
        local name, bagID = frame:GetName(), frame:GetID()
        if not name then return end
        for i = 1, 50 do
            local button = _G[name .. "Item" .. i]
            if button then fn(button, bagID, button:GetID()) end
        end
    end
end

-- ---- container frames ----------------------------------------------------------------
function Bags:SkinContainerFrame(frame)
    if not frame then return end
    self.frames = self.frames or {}
    self.frames[frame] = true

    if not frame.jugoBackdrop then
        local tex = Textures()

        local shadow = CreateFrame("Frame", nil, frame)
        shadow:SetPoint("TOPLEFT", -10, 10)
        shadow:SetPoint("BOTTOMRIGHT", 10, -10)
        shadow:SetFrameLevel(math.max(1, frame:GetFrameLevel() - 2))
        local shadowTex = shadow:CreateTexture(nil, "BACKGROUND")
        shadowTex:SetAllPoints()
        shadowTex:SetTexture(tex.hqShadow or tex.glow)
        shadowTex:SetVertexColor(0, 0, 0, 0)   -- flat style: no shadow
        frame.jugoShadow = shadow

        local glow = CreateFrame("Frame", nil, frame)
        glow:SetPoint("TOPLEFT", -5, 5)
        glow:SetPoint("BOTTOMRIGHT", 5, -5)
        glow:SetFrameLevel(math.max(1, frame:GetFrameLevel() - 1))
        frame.jugoGlowTex = glow:CreateTexture(nil, "BACKGROUND")
        frame.jugoGlowTex:SetAllPoints()
        frame.jugoGlowTex:SetTexture(tex.hqGlow or tex.glow)
        frame.jugoGlow = glow

        local backdrop = CreateFrame("Frame", nil, frame, "BackdropTemplate")
        backdrop:SetAllPoints()
        backdrop:SetFrameLevel(math.max(1, frame:GetFrameLevel() - 1))
        backdrop:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
        backdrop:SetBackdropColor(unpack(JugoUI.Surface.frame))
        backdrop:SetBackdropBorderColor(unpack(JugoUI.Surface.border))
        frame.jugoTopGrad = backdrop:CreateTexture(nil, "OVERLAY", nil, 7)
        frame.jugoTopGrad:SetHeight(2)
        frame.jugoTopGrad:SetPoint("TOPLEFT")
        frame.jugoTopGrad:SetPoint("TOPRIGHT")
        frame.jugoTopGrad:SetTexture(WHITE)
        frame.jugoBackdrop = backdrop
    end

    frame.jugoShadow:Show()
    frame.jugoGlow:Show()
    frame.jugoBackdrop:Show()
    if frame.NineSlice then frame.NineSlice:Hide() end
    if frame.Bg then frame.Bg:Hide() end
    self:ThemeContainerFrame(frame)
    frame.jugoSkinned = true
end

function Bags:ThemeContainerFrame(frame)
    if not frame.jugoGlowTex then return end
    local tr, tg, tb = Util.GetThemeColor()
    frame.jugoGlowTex:SetVertexColor(tr, tg, tb, 0)   -- flat style: no glow
    frame.jugoTopGrad:SetColorTexture(tr, tg, tb, 0.9)
end

function Bags:UnskinContainerFrame(frame)
    if frame.jugoShadow then frame.jugoShadow:Hide() end
    if frame.jugoGlow then frame.jugoGlow:Hide() end
    if frame.jugoBackdrop then frame.jugoBackdrop:Hide() end
    if frame.NineSlice then frame.NineSlice:Show() end
    if frame.Bg then frame.Bg:Show() end
    frame.jugoSkinned = false
end

-- ---- item buttons ----------------------------------------------------------------------------
function Bags:SkinItemButton(button)
    self.buttons = self.buttons or {}
    self.buttons[button] = true

    if not button.jugoBG then
        local tex = Textures()

        button.jugoShadow = button:CreateTexture(nil, "BACKGROUND", nil, -2)
        button.jugoShadow:SetPoint("TOPLEFT", -3, 3)
        button.jugoShadow:SetPoint("BOTTOMRIGHT", 3, -3)
        button.jugoShadow:SetTexture(tex.hqShadow or tex.glow)
        button.jugoShadow:SetVertexColor(0, 0, 0, 0)

        button.jugoBG = button:CreateTexture(nil, "BACKGROUND", nil, 0)
        button.jugoBG:SetAllPoints()
        button.jugoBG:SetColorTexture(0.07, 0.075, 0.09, 0.95)

        button.jugoBorder = button:CreateTexture(nil, "BACKGROUND", nil, -1)
        button.jugoBorder:SetPoint("TOPLEFT", -1, 1)
        button.jugoBorder:SetPoint("BOTTOMRIGHT", 1, -1)
        button.jugoBorder:SetColorTexture(1, 1, 1, 1)   -- a 1px ring; tinted by item quality

        button.jugoShine = button:CreateTexture(nil, "OVERLAY", nil, 7)
        button.jugoShine:SetPoint("TOPLEFT")
        button.jugoShine:SetPoint("TOPRIGHT")
        button.jugoShine:SetHeight(8)
        button.jugoShine:SetTexture(WHITE)
        button.jugoShine:SetVertexColor(1, 1, 1, 0)   -- flat style: no shine

        button.jugoIlvl = button:CreateFontString(nil, "OVERLAY")
        button.jugoIlvl:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
        button.jugoIlvl:SetPoint("BOTTOMRIGHT", -1, 1)
        button.jugoIlvl:SetJustifyH("RIGHT")

        button.jugoJunk = button:CreateTexture(nil, "OVERLAY")
        button.jugoJunk:SetSize(14, 14)
        button.jugoJunk:SetPoint("TOPLEFT", 2, -2)
        button.jugoJunk:SetTexture("Interface\\Buttons\\UI-GroupLoot-Coin-Up")
    end

    button.jugoShadow:Show()
    button.jugoBG:Show()
    button.jugoBorder:Show()
    button.jugoShine:Show()
    local icon = button.icon or button.Icon
    if icon then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    if button.NormalTexture then button.NormalTexture:SetAlpha(0) end
    local normal = button.GetNormalTexture and button:GetNormalTexture()
    if normal then normal:SetAlpha(0) end
    button.jugoSkinned = true
end

function Bags:UnskinItemButton(button)
    for _, key in ipairs({ "jugoShadow", "jugoBG", "jugoBorder", "jugoShine", "jugoJunk" }) do
        if button[key] then button[key]:Hide() end
    end
    if button.jugoIlvl then button.jugoIlvl:SetText("") end
    local icon = button.icon or button.Icon
    if icon then icon:SetTexCoord(0, 1, 0, 1) end
    if button.NormalTexture then button.NormalTexture:SetAlpha(1) end
    local normal = button.GetNormalTexture and button:GetNormalTexture()
    if normal then normal:SetAlpha(1) end
    button.jugoSkinned = false
end

-- Equipment item level, read synchronously (bag items are always cached).
local function EquipmentLevel(bagID, slotID, info)
    local link = info and info.hyperlink
    if not link then return end
    local _, _, _, equipLoc, _, classID = ItemInfoInstant(link)
    if not ((classID == 2 or classID == 4) and equipLoc and equipLoc ~= "") then return end

    local level
    if ItemLocation and C_Item and C_Item.GetCurrentItemLevel then
        local location = ItemLocation:CreateFromBagAndSlot(bagID, slotID)
        if C_Item.DoesItemExist(location) then level = C_Item.GetCurrentItemLevel(location) end
    end
    if not level and C_Item and C_Item.GetDetailedItemLevelInfo then
        level = C_Item.GetDetailedItemLevelInfo(link)
    end
    if level and level > 1 then return level end
end

function Bags:UpdateButton(button, bagID, slotID)
    if not button then return end
    if not button.jugoSkinned then self:SkinItemButton(button) end
    bagID = bagID or (button.GetBagID and button:GetBagID())
    slotID = slotID or (button.GetID and button:GetID())
    if not bagID or not slotID then return end

    local info = C_Container.GetContainerItemInfo(bagID, slotID)

    -- quality glow
    local tr, tg, tb = Util.GetThemeColor()
    local r, g, b
    if self:GetSetting("qualityBorder") and info and info.quality and info.quality > 1 then
        r, g, b = QualityColor(info.quality)
    end
    if r then
        button.jugoBorder:SetVertexColor(r, g, b, 0.9)
    else
        button.jugoBorder:SetVertexColor(1, 1, 1, 0.10)
    end

    -- item level
    local level = self:GetSetting("showItemLevel") and EquipmentLevel(bagID, slotID, info)
    if level then
        local qr, qg, qb
        if info.quality and info.quality > 1 then qr, qg, qb = QualityColor(info.quality) end
        button.jugoIlvl:SetTextColor(qr or 1, qg or 1, qb or 0.6)
        button.jugoIlvl:SetText(level)
    else
        button.jugoIlvl:SetText("")
    end

    -- junk coin
    local junk = self:GetSetting("showJunk") and info and info.quality == Enum.ItemQuality.Poor
    button.jugoJunk:SetShown(junk and true or false)
end

function Bags:UpdateContainerFrame(frame)
    if not (self.active and frame) then return end
    if not frame.jugoSkinned then self:SkinContainerFrame(frame) end
    EachButton(frame, function(button, bagID, slotID)
        self:UpdateButton(button, bagID, slotID)
    end)
end

function Bags:UpdateAllButtons()
    if not self.active then return end
    EachContainer(function(frame)
        if frame:IsShown() then self:UpdateContainerFrame(frame) end
    end)
end

function Bags:SkinBags()
    EachContainer(function(frame)
        if not frame.jugoSkinned then self:SkinContainerFrame(frame) end
    end)
end

-- ---- settings used by the config -----------------------------------------------------
function Bags:SetScale(value)
    if not self.active then return end
    if InCombatLockdown() then self.pendingApply = true; return end
    local scale = (value or self:GetSetting("scale") or 100) / 100
    EachContainer(function(frame) frame:SetScale(scale) end)
end

function Bags:SetAlpha(value)
    if not self.active then return end
    local alpha = (value or self:GetSetting("alpha") or 100) / 100
    EachContainer(function(frame) frame:SetAlpha(alpha) end)
end

function Bags:GetOneBag()
    if C_Container and C_Container.GetCombinedBagsSetting then
        return C_Container.GetCombinedBagsSetting()
    end
    return GetCVar and GetCVar("combinedBags") == "1" or false
end

-- Blizzard's "combine bags". Reopens open bags so the change shows at once.
function Bags:SetOneBag(enabled)
    enabled = enabled and true or false
    -- the bag setting reorders protected container frames: not in combat
    if InCombatLockdown() then
        Util.AfterCombat("Bags.oneBag", function() Bags:SetOneBag(enabled) end)
        return
    end
    if C_Container and C_Container.SetCombinedBagsSetting then
        C_Container.SetCombinedBagsSetting(enabled)
    elseif SetCVar then
        Util.SetCVar("combinedBags", enabled and "1" or "0")
    end
    self:SetSetting("oneBag", enabled)

    if _G.ContainerFrame1 and _G.ContainerFrame1:IsShown() and not InCombatLockdown() then
        CloseAllBags()
        C_Timer.After(REFRESH_DELAY, OpenAllBags)
    end
end

-- Opt-in: Blizzard's own sort when the bags are opened (never in combat).
function Bags:AutoSort()
    if not self:GetSetting("autoSort") or InCombatLockdown() then return end
    if C_Container and C_Container.SortBags then
        pcall(C_Container.SortBags)
    elseif SortBags then
        pcall(SortBags)
    end
end

-- ---- hooks (installed once; they check `active`) ---------------------------------------
function Bags:HookFrame(frame)
    self.hooked = self.hooked or {}
    if self.hooked[frame] or not frame.UpdateItems then return end
    self.hooked[frame] = true
    hooksecurefunc(frame, "UpdateItems", function(f)
        if self.active then self:UpdateContainerFrame(f) end
    end)
end

function Bags:SetupHooks()
    EachContainer(function(frame) self:HookFrame(frame) end)
    local container = _G.ContainerFrameContainer
    if container and container.ContainerFrames then
        for _, frame in ipairs(container.ContainerFrames) do self:HookFrame(frame) end
    end

    if not self.globalHooks then
        self.globalHooks = true
        if _G.OpenAllBags then
            hooksecurefunc("OpenAllBags", function()
                if self.active then self:QueueRefresh(true) end
            end)
        end
        if _G.ToggleAllBags then
            hooksecurefunc("ToggleAllBags", function()
                if self.active then self:QueueRefresh(false) end
            end)
        end
    end
end

-- Coalesce bursts (bag opens, BAG_UPDATE_DELAYED) into one pass.
function Bags:QueueRefresh(sort)
    if sort then self.wantSort = true end
    if self.refreshQueued then return end
    self.refreshQueued = true
    C_Timer.After(REFRESH_DELAY, function()
        self.refreshQueued = false
        if not self.active then return end
        local doSort = self.wantSort
        self.wantSort = false
        self:SetupHooks()
        self:SkinBags()
        self:SetAlpha()
        self:SetScale()
        self:UpdateAllButtons()
        if doSort then self:AutoSort() end
    end)
end

-- ---- lifecycle ------------------------------------------------------------------------------------
function Bags:OnEnteringWorld()
    self:QueueRefresh(false)
end

-- Dispatched by the Core on PLAYER_REGEN_ENABLED.
function Bags:OnCombatEnd()
    if self.pendingApply then
        self.pendingApply = false
        self:SetScale()
    end
end

function Bags:OnEnable()
    self.active = true
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnEnteringWorld")
    self:RegisterEvent("BAG_UPDATE_DELAYED", "OnEnteringWorld")
    self:RegisterEventSafe("BAG_OPEN", "OnEnteringWorld")   -- not an event on every client

    -- Apply the stored "combine bags" choice; leave Blizzard's setting alone
    -- while the profile has none.
    local oneBag = self:GetSetting("oneBag")
    if oneBag ~= nil and oneBag ~= self:GetOneBag() then self:SetOneBag(oneBag) end

    self:SetupHooks()
    self:QueueRefresh(false)
end

function Bags:OnDisable()
    self.active = false
    self.refreshQueued = false
    local combat = InCombatLockdown()
    EachContainer(function(frame)
        if not combat then frame:SetScale(1) end
        frame:SetAlpha(1)
    end)
    for frame in pairs(self.frames or {}) do self:UnskinContainerFrame(frame) end
    for button in pairs(self.buttons or {}) do self:UnskinItemButton(button) end
end

function Bags:OnUpdate()
    if not self.active then return end
    for frame in pairs(self.frames or {}) do self:ThemeContainerFrame(frame) end
    self:UpdateAllButtons()
end

-- Called by the config widgets and by the theme change in Skins.
function Bags:ApplySettings()
    if not self:Sync() then return end
    self:QueueRefresh(false)
    for frame in pairs(self.frames or {}) do self:ThemeContainerFrame(frame) end
end
