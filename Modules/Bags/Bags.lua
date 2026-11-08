-- JugoUI Bags
-- Skins Blizzard's bag frames with custom styling
-- WoW Retail 11.x

local ADDON_NAME, JugoUI = ...

local Bags = JugoUI.Core:CreateModule("Bags")
JugoUI.Bags = Bags
JugoUI.Core:RegisterModule("Bags", Bags)

-- Locals for performance
local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetItemQualityColor = C_Item and C_Item.GetItemQualityColor or GetItemQualityColor
local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant or GetItemInfo
local NUM_TOTAL_BAG_FRAMES = NUM_TOTAL_BAG_FRAMES or 13

-- Get theme color (uses centralized utility)
local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

local function GetDB(key, default)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.bags then
        local val = JugoUI.db.profile.bags[key]
        if val ~= nil then return val end
    end
    return default
end

function Bags:OnInitialize()
    self.db = JugoUI.db.profile.bags or {}
    self.skinned = false
    self.skinnedButtons = {}
    self.hookedFrames = {}
end

function Bags:OnEnable()
    self.enabled = true
    self:RegisterBagEvents()
    -- Apply OneBag setting on enable
    C_Timer.After(0.1, function()
        self:SetOneBag(GetDB("oneBag", false))
    end)
end

function Bags:OnDisable()
    self.enabled = false
end

-- Config callbacks

-- Toggle OneBag (combined bags) mode - like Blizzard's "Combine Bags"
function Bags:SetOneBag(enabled)
    if C_Container and C_Container.SetCombinedBagsSetting then
        -- Modern API (TWW+)
        C_Container.SetCombinedBagsSetting(enabled)
    elseif SetCVar then
        -- Fallback to CVar
        SetCVar("combinedBags", enabled and "1" or "0")
    end

    -- Store setting
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.bags then
        JugoUI.db.profile.bags.oneBag = enabled
    end

    -- Close and reopen bags to apply change
    if ContainerFrame1 and ContainerFrame1:IsShown() then
        CloseAllBags()
        C_Timer.After(0.1, function()
            OpenAllBags()
        end)
    end
end

-- Get current OneBag state
function Bags:GetOneBag()
    if C_Container and C_Container.GetCombinedBagsSetting then
        return C_Container.GetCombinedBagsSetting()
    elseif GetCVar then
        return GetCVar("combinedBags") == "1"
    end
    return false
end

-- Auto-sort the bags when opened (opt-in). Uses Blizzard's own sort, which is
-- safe to call from addons; skipped in combat.
function Bags:AutoSort()
    local db = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.bags
    if not (db and db.autoSort) then return end
    if InCombatLockdown() then return end
    if C_Container and C_Container.SortBags then
        pcall(C_Container.SortBags)
    elseif SortBags then
        pcall(SortBags)
    end
end

function Bags:SetScale(val)
    local scale = (val or 100) / 100
    if ContainerFrameCombinedBags then
        ContainerFrameCombinedBags:SetScale(scale)
    end
    for i = 1, NUM_TOTAL_BAG_FRAMES do
        local cf = _G["ContainerFrame" .. i]
        if cf then cf:SetScale(scale) end
    end
end

function Bags:SetAlpha(val)
    local alpha = (val or 100) / 100
    if ContainerFrameCombinedBags then
        ContainerFrameCombinedBags:SetAlpha(alpha)
    end
    for i = 1, NUM_TOTAL_BAG_FRAMES do
        local cf = _G["ContainerFrame" .. i]
        if cf then cf:SetAlpha(alpha) end
    end
end

function Bags:ApplySettings()
    self:SetScale(GetDB("scale", 100))
    self:SetAlpha(GetDB("alpha", 100))
    self:UpdateAllButtons()
end

function Bags:UpdateCurrency()
    -- Currency display handled by Blizzard
end

function Bags:RegisterBagEvents()
    local bagModule = self
    local eventFrame = CreateFrame("Frame")

    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
    eventFrame:RegisterEvent("BAG_OPEN")
    eventFrame:RegisterEvent("PLAYERBANKSLOTS_CHANGED")

    eventFrame:SetScript("OnEvent", function(_, event, ...)
        if not bagModule.enabled then return end

        if event == "PLAYER_ENTERING_WORLD" then
            C_Timer.After(0.5, function()
                bagModule:SetupHooks()
                bagModule:SkinBags()
                bagModule:ApplySettings()
            end)
        elseif event == "BAG_UPDATE_DELAYED" then
            bagModule:UpdateAllButtons()
        elseif event == "BAG_OPEN" then
            local bagID = ...
            C_Timer.After(0.1, function()
                bagModule:SkinBags()
                bagModule:UpdateAllButtons()
            end)
        end
    end)

    -- Hook OpenAllBags
    hooksecurefunc("OpenAllBags", function()
        if not bagModule.enabled then return end
        C_Timer.After(0.1, function()
            bagModule:SkinBags()
            bagModule:ApplySettings()
            bagModule:AutoSort()
        end)
    end)

    -- Hook ToggleAllBags
    if ToggleAllBags then
        hooksecurefunc("ToggleAllBags", function()
            if not bagModule.enabled then return end
            C_Timer.After(0.1, function()
                bagModule:SkinBags()
                bagModule:ApplySettings()
            end)
        end)
    end
end

function Bags:SetupHooks()
    local bagModule = self

    -- Hook combined bags frame
    if ContainerFrameCombinedBags and not self.hookedFrames[ContainerFrameCombinedBags] then
        self.hookedFrames[ContainerFrameCombinedBags] = true

        if ContainerFrameCombinedBags.UpdateItems then
            hooksecurefunc(ContainerFrameCombinedBags, "UpdateItems", function(frame)
                if not bagModule.enabled then return end
                bagModule:UpdateContainerFrame(frame)
            end)
        end
    end

    -- Hook individual container frames
    for i = 1, NUM_TOTAL_BAG_FRAMES do
        local cf = _G["ContainerFrame" .. i]
        if cf and not self.hookedFrames[cf] then
            self.hookedFrames[cf] = true

            if cf.UpdateItems then
                hooksecurefunc(cf, "UpdateItems", function(frame)
                    if not bagModule.enabled then return end
                    bagModule:UpdateContainerFrame(frame)
                end)
            end
        end
    end

    -- Also hook ContainerFrameContainer if it exists
    if ContainerFrameContainer and ContainerFrameContainer.ContainerFrames then
        for _, cf in ipairs(ContainerFrameContainer.ContainerFrames) do
            if cf and not self.hookedFrames[cf] then
                self.hookedFrames[cf] = true

                if cf.UpdateItems then
                    hooksecurefunc(cf, "UpdateItems", function(frame)
                        if not bagModule.enabled then return end
                        bagModule:UpdateContainerFrame(frame)
                    end)
                end
            end
        end
    end
end

function Bags:UpdateContainerFrame(frame)
    if not frame then return end

    self:SkinContainerFrame(frame)

    -- Modern WoW: Use EnumerateValidItems
    if frame.EnumerateValidItems then
        for _, itemButton in frame:EnumerateValidItems() do
            local bagID = itemButton.GetBagID and itemButton:GetBagID()
            local slotID = itemButton.GetID and itemButton:GetID()
            if bagID and slotID then
                self:UpdateBagButton(itemButton, bagID, slotID)
            end
        end
        return
    end

    -- Fallback: Use Items array
    if frame.Items then
        for _, itemButton in ipairs(frame.Items) do
            local bagID = itemButton.GetBagID and itemButton:GetBagID()
            local slotID = itemButton.GetID and itemButton:GetID()
            if bagID and slotID then
                self:UpdateBagButton(itemButton, bagID, slotID)
            end
        end
        return
    end

    -- Legacy fallback: Use named buttons
    local bagID = frame:GetID()
    local frameName = frame:GetName()
    if frameName then
        for i = 1, 50 do
            local button = _G[frameName .. "Item" .. i]
            if button then
                local slotID = button:GetID()
                self:UpdateBagButton(button, bagID, slotID)
            end
        end
    end
end

function Bags:UpdateBagButton(button, bagID, slotID)
    if not button then return end

    -- Skin button if needed
    if not button.jugoSkinned then
        self:SkinItemButton(button)
    end

    -- Get bag and slot IDs
    bagID = bagID or (button.GetBagID and button:GetBagID())
    slotID = slotID or (button.GetID and button:GetID())

    if not bagID or not slotID then return end

    local info = GetContainerItemInfo(bagID, slotID)

    -- Update quality border
    self:UpdateQualityBorder(button, info)

    -- Update item level
    self:UpdateItemLevel(button, bagID, slotID, info)

    -- Update junk icon
    self:UpdateJunkIcon(button, info)
end

function Bags:UpdateQualityBorder(button, info)
    if not button.jugoBorder then return end

    if GetDB("qualityBorder", true) and info and info.quality and info.quality > 1 then
        local r, g, b = GetItemQualityColor(info.quality)
        if r then
            button.jugoBorder:SetVertexColor(r, g, b, 0.5)
            return
        end
    end

    local tr, tg, tb = GetThemeColor()
    button.jugoBorder:SetVertexColor(tr, tg, tb, 0.1)
end

function Bags:SkinBags()
    if self.skinned then return end

    -- Skin combined bags frame
    if ContainerFrameCombinedBags then
        self:SkinContainerFrame(ContainerFrameCombinedBags)
    end

    -- Skin individual container frames
    for i = 1, NUM_TOTAL_BAG_FRAMES do
        local cf = _G["ContainerFrame" .. i]
        if cf then
            self:SkinContainerFrame(cf)
        end
    end

    self.skinned = true
end

function Bags:SkinContainerFrame(frame)
    if not frame or frame.jugoSkinned then return end

    local tr, tg, tb = GetThemeColor()

    -- Soft outer shadow
    if not frame.jugoShadow then
        local shadow = CreateFrame("Frame", nil, frame)
        shadow:SetPoint("TOPLEFT", -10, 10)
        shadow:SetPoint("BOTTOMRIGHT", 10, -10)
        shadow:SetFrameLevel(math.max(1, frame:GetFrameLevel() - 2))

        local shadowTex = shadow:CreateTexture(nil, "BACKGROUND")
        shadowTex:SetAllPoints()
        shadowTex:SetTexture(JugoUI.Media.textures.hqShadow or JugoUI.Media.textures.glow)
        shadowTex:SetVertexColor(0, 0, 0, 0.6)
        frame.jugoShadow = shadow
    end

    -- Theme glow
    if not frame.jugoGlow then
        local glow = CreateFrame("Frame", nil, frame)
        glow:SetPoint("TOPLEFT", -5, 5)
        glow:SetPoint("BOTTOMRIGHT", 5, -5)
        glow:SetFrameLevel(math.max(1, frame:GetFrameLevel() - 1))

        local glowTex = glow:CreateTexture(nil, "BACKGROUND")
        glowTex:SetAllPoints()
        glowTex:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow)
        glowTex:SetVertexColor(tr, tg, tb, 0.15)
        frame.jugoGlow = glow
    end

    -- Add custom backdrop (clean, no border)
    if not frame.jugoBackdrop then
        local backdrop = CreateFrame("Frame", nil, frame, "BackdropTemplate")
        backdrop:SetAllPoints()
        backdrop:SetFrameLevel(math.max(1, frame:GetFrameLevel() - 1))
        backdrop:SetBackdrop({
            bgFile = JugoUI.Media.textures.hqPanelBG or "Interface\\Buttons\\WHITE8X8",
        })
        backdrop:SetBackdropColor(0.02, 0.02, 0.04, 0.95)
        frame.jugoBackdrop = backdrop

        -- Top gradient accent
        local topGrad = backdrop:CreateTexture(nil, "OVERLAY", nil, 7)
        topGrad:SetHeight(3)
        topGrad:SetPoint("TOPLEFT", 0, 0)
        topGrad:SetPoint("TOPRIGHT", 0, 0)
        topGrad:SetTexture("Interface\\Buttons\\WHITE8X8")
        JugoUI.Util.SetGradient(topGrad, "VERTICAL", tr, tg, tb, 0.5, tr, tg, tb, 0)
    end

    -- Hide default background textures
    if frame.NineSlice then frame.NineSlice:Hide() end
    if frame.Bg then frame.Bg:Hide() end

    -- Skin all item buttons in this container
    self:SkinItemButtons(frame)

    frame.jugoSkinned = true
end

function Bags:SkinItemButtons(containerFrame)
    -- Skin via EnumerateValidItems
    if containerFrame.EnumerateValidItems then
        for _, btn in containerFrame:EnumerateValidItems() do
            if btn and not btn.jugoSkinned then
                self:SkinItemButton(btn)
            end
        end
    end

    -- Skin via Items array
    if containerFrame.Items then
        for _, btn in ipairs(containerFrame.Items) do
            if btn and not btn.jugoSkinned then
                self:SkinItemButton(btn)
            end
        end
    end

    -- Skin via named buttons (legacy)
    local frameName = containerFrame:GetName()
    if frameName then
        for i = 1, 50 do
            local btn = _G[frameName .. "Item" .. i]
            if btn and not btn.jugoSkinned then
                self:SkinItemButton(btn)
            end
        end
    end
end

function Bags:SkinItemButton(button)
    if not button or button.jugoSkinned then return end

    local tr, tg, tb = GetThemeColor()

    -- Soft shadow (no hard border)
    if not button.jugoShadow then
        local shadow = button:CreateTexture(nil, "BACKGROUND", nil, -2)
        shadow:SetPoint("TOPLEFT", -3, 3)
        shadow:SetPoint("BOTTOMRIGHT", 3, -3)
        shadow:SetTexture(JugoUI.Media.textures.hqShadow or JugoUI.Media.textures.glow)
        shadow:SetVertexColor(0, 0, 0, 0.4)
        button.jugoShadow = shadow
    end

    -- Create custom background
    if not button.jugoBG then
        local bg = button:CreateTexture(nil, "BACKGROUND", nil, 0)
        bg:SetAllPoints()
        bg:SetColorTexture(0.04, 0.04, 0.07, 0.9)
        button.jugoBG = bg
    end

    -- Subtle theme glow (for quality border replacement)
    if not button.jugoBorder then
        local border = button:CreateTexture(nil, "BACKGROUND", nil, -1)
        border:SetPoint("TOPLEFT", -2, 2)
        border:SetPoint("BOTTOMRIGHT", 2, -2)
        border:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow)
        border:SetVertexColor(tr, tg, tb, 0.1)
        button.jugoBorder = border
    end

    -- Style icon
    local icon = button.icon or button.Icon
    if icon then
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end

    -- Glass shine overlay
    if not button.jugoShine then
        local shine = button:CreateTexture(nil, "OVERLAY", nil, 7)
        shine:SetPoint("TOPLEFT", 0, 0)
        shine:SetPoint("TOPRIGHT", 0, 0)
        shine:SetHeight(8)
        shine:SetTexture("Interface\\Buttons\\WHITE8X8")
        JugoUI.Util.SetGradient(shine, "VERTICAL", 1, 1, 1, 0.12, 1, 1, 1, 0)
        button.jugoShine = shine
    end

    -- Hide default textures
    if button.NormalTexture then button.NormalTexture:SetAlpha(0) end
    local nt = button:GetNormalTexture()
    if nt then nt:SetAlpha(0) end

    -- Track this button
    self.skinnedButtons[button] = true
    button.jugoSkinned = true
end

function Bags:UpdateItemLevel(button, bagID, slotID, info)
    -- Create item level text if needed
    if not button.jugoIlvl then
        local ilvlText = button:CreateFontString(nil, "OVERLAY")
        ilvlText:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
        ilvlText:SetPoint("BOTTOMRIGHT", -1, 1)
        ilvlText:SetJustifyH("RIGHT")
        button.jugoIlvl = ilvlText
    end

    -- Check if feature is enabled
    if not GetDB("showItemLevel", true) then
        button.jugoIlvl:SetText("")
        return
    end

    -- Clear if no item
    if not info or not info.hyperlink then
        button.jugoIlvl:SetText("")
        return
    end

    -- Create Item object for reliable data
    local item = Item:CreateFromBagAndSlot(bagID, slotID)
    if not item or item:IsItemEmpty() then
        button.jugoIlvl:SetText("")
        return
    end

    -- Store reference to update text after load
    local ilvlText = button.jugoIlvl

    -- Load item data then update
    item:ContinueOnItemLoad(function()
        -- Verify button still exists and is valid
        if not button or not button.jugoIlvl then return end

        local itemLink = item:GetItemLink()
        if not itemLink then
            ilvlText:SetText("")
            return
        end

        -- Check if it's equipment
        local _, _, _, itemEquipLoc, _, classID = GetItemInfoInstant(itemLink)

        -- classID 2 = Weapon, classID 4 = Armor
        local isEquipment = (classID == 2 or classID == 4) and itemEquipLoc and itemEquipLoc ~= ""

        if isEquipment then
            local ilvl = item:GetCurrentItemLevel()
            if ilvl and ilvl > 1 then
                -- Set quality color
                local quality = item:GetItemQuality()
                if quality and quality > 1 then
                    local r, g, b = GetItemQualityColor(quality)
                    if r then
                        ilvlText:SetTextColor(r, g, b)
                    else
                        ilvlText:SetTextColor(1, 1, 0.6)
                    end
                else
                    ilvlText:SetTextColor(1, 1, 0.6)
                end
                ilvlText:SetText(ilvl)
            else
                ilvlText:SetText("")
            end
        else
            ilvlText:SetText("")
        end
    end)
end

function Bags:UpdateJunkIcon(button, info)
    -- Create junk icon if needed
    if not button.jugoJunk then
        local junkIcon = button:CreateTexture(nil, "OVERLAY")
        junkIcon:SetSize(14, 14)
        junkIcon:SetPoint("TOPLEFT", 2, -2)
        junkIcon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Coin-Up")
        button.jugoJunk = junkIcon
    end

    -- Check if feature is enabled
    if not GetDB("showJunk", true) then
        button.jugoJunk:Hide()
        return
    end

    -- Show for junk items
    if info and info.quality == Enum.ItemQuality.Poor then
        button.jugoJunk:Show()
    else
        button.jugoJunk:Hide()
    end
end

function Bags:UpdateAllButtons()
    -- Update combined bags
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then
        self:UpdateContainerFrame(ContainerFrameCombinedBags)
    end

    -- Update individual container frames
    for i = 1, NUM_TOTAL_BAG_FRAMES do
        local cf = _G["ContainerFrame" .. i]
        if cf and cf:IsShown() then
            self:UpdateContainerFrame(cf)
        end
    end
end
