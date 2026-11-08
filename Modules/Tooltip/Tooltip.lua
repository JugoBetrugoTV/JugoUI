-- JugoUI Tooltip
-- Enhanced tooltip styling with class colors, border effects, and rich information

local ADDON_NAME, JugoUI = ...

local TooltipMod = JugoUI.Core:CreateModule("Tooltip")
JugoUI.Tooltip = TooltipMod

-- Register module immediately
JugoUI.Core:RegisterModule("Tooltip", TooltipMod)

-- Get theme color (uses centralized utility)
local function GetThemeColor() return JugoUI.Util.GetThemeColor() end

-- Initialize the module
function TooltipMod:OnInitialize()
    self.db = JugoUI.db.profile.tooltip
end

-- Enable the module
function TooltipMod:OnEnable()
    self.enabled = true
    self:SetupTooltip()
end

-- Disable the module
function TooltipMod:OnDisable()
    self.enabled = false
end

-- Apply settings (called when settings change)
function TooltipMod:ApplySettings()
    if not self.enabled then return end

    -- Refresh db reference
    self.db = JugoUI.db.profile.tooltip

    -- Update scale
    local scale = (self.db and self.db.scale) or 100
    GameTooltip:SetScale(scale / 100)

    -- Re-style tooltips if needed
    self:StyleTooltip(GameTooltip)

    -- Style other tooltips too
    local tooltips = {
        ItemRefTooltip,
        ItemRefShoppingTooltip1,
        ItemRefShoppingTooltip2,
        ShoppingTooltip1,
        ShoppingTooltip2,
    }

    for _, tt in pairs(tooltips) do
        if tt then
            self:StyleTooltip(tt)
        end
    end
end

-- Setup tooltip
function TooltipMod:SetupTooltip()
    -- Style GameTooltip
    self:StyleTooltip(GameTooltip)

    -- Style other common tooltips
    local tooltips = {
        ItemRefTooltip,
        ItemRefShoppingTooltip1,
        ItemRefShoppingTooltip2,
        ShoppingTooltip1,
        ShoppingTooltip2,
        WorldMapTooltip,
        EmbeddedItemTooltip,
    }

    for _, tt in pairs(tooltips) do
        if tt then
            self:StyleTooltip(tt)
        end
    end

    -- Scale
    local scale = (self.db and self.db.scale) or 100
    GameTooltip:SetScale(scale / 100)

    -- Hook tooltip show
    GameTooltip:HookScript("OnShow", function(tooltip)
        TooltipMod:OnTooltipShow(tooltip)
    end)

    -- Use modern TooltipDataProcessor for unit tooltips (WoW 10.0+)
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip)
            if tooltip == GameTooltip then
                TooltipMod:OnUnitTooltip(tooltip)
            end
        end)

        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
            if tooltip == GameTooltip then
                TooltipMod:OnItemTooltip(tooltip)
            end
        end)

        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, function(tooltip)
            if tooltip == GameTooltip then
                TooltipMod:OnSpellTooltip(tooltip)
            end
        end)
    end

    -- Anchor to cursor if enabled
    local anchorCursor = (self.db and self.db.anchorCursor)
    if anchorCursor then
        hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip, parent)
            tooltip:SetOwner(parent, "ANCHOR_CURSOR")
        end)
    end
end

-- Style a tooltip
function TooltipMod:StyleTooltip(tooltip)
    -- Deliberately NOT guarded by tooltip.JugoStyled any more: this function only
    -- sets colours (it creates nothing), so re-running it is harmless -- and the
    -- old guard meant changing the background setting did nothing until reload.
    local tr, tg, tb = GetThemeColor()

    -- Modern tooltip uses NineSlice
    if tooltip.NineSlice then
        if self.db and self.db.darkBg == false then
            -- Blizzard-like dark blue instead of the near-black JugoUI look
            tooltip.NineSlice:SetCenterColor(0.09, 0.09, 0.19, 0.9)
        else
            tooltip.NineSlice:SetCenterColor(0.02, 0.02, 0.05, 0.95)
        end
        tooltip.NineSlice:SetBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)
    end

    -- NOTE: We intentionally do NOT add a BackdropTemplate "glow" frame anchored
    -- to the tooltip. In arena the tooltip's width can become a secret value, and
    -- Blizzard's Backdrop:SetupTextureCoordinates() then errors ("arithmetic on
    -- secret width, tainted by JugoUI"). The themed border via NineSlice above is
    -- enough and is secret-safe.

    tooltip.JugoStyled = true
end

-- On tooltip show
function TooltipMod:OnTooltipShow(tooltip)
    local tr, tg, tb = GetThemeColor()

    -- Re-apply styling each time. This runs on EVERY tooltip, so it has to honour
    -- the background setting too -- otherwise it would instantly overwrite it.
    if tooltip.NineSlice then
        if self.db and self.db.darkBg == false then
            tooltip.NineSlice:SetCenterColor(0.09, 0.09, 0.19, 0.9)
        else
            tooltip.NineSlice:SetCenterColor(0.02, 0.02, 0.05, 0.95)
        end
        tooltip.NineSlice:SetBorderColor(tr * 0.5, tg * 0.5, tb * 0.5, 1)
    end

    -- Reset glow color to theme
    if tooltip.JugoGlow then
        tooltip.JugoGlow:SetBackdropBorderColor(tr, tg, tb, 0.3)
    end

    -- Hide in combat if enabled
    local hideInCombat = (self.db and self.db.hideInCombat)
    if hideInCombat and InCombatLockdown() then
        tooltip:Hide()
        return
    end
end

-- Track if we've already added info to this tooltip instance
local tooltipProcessed = {}

-- Get PvP rating for bracket
local function GetPvPRating(bracketIndex)
    if not GetPersonalRatedInfo then return 0 end
    local rating = GetPersonalRatedInfo(bracketIndex) or 0
    return rating
end

-- Get highest PvP rating
local function GetHighestPvPRating()
    local highestRating = 0
    local highestBracket = ""

    local brackets = {
        {index = 7, name = "Solo Shuffle"},
        {index = 1, name = "2v2"},
        {index = 2, name = "3v3"},
        {index = 4, name = "10v10 RBG"},
    }

    for _, bracket in ipairs(brackets) do
        local rating = GetPvPRating(bracket.index)
        if rating > highestRating then
            highestRating = rating
            highestBracket = bracket.name
        end
    end

    return highestRating, highestBracket
end

-- Get rating color based on rating value
local function GetRatingColor(rating)
    if rating >= 2400 then return "|cffff8000"      -- Orange (Gladiator)
    elseif rating >= 2100 then return "|cffa335ee"  -- Purple (Duelist)
    elseif rating >= 1800 then return "|cff0070dd"  -- Blue (Rival)
    elseif rating >= 1600 then return "|cff1eff00"  -- Green (Challenger)
    else return "|cffffffff" end                     -- White
end

-- On unit tooltip
function TooltipMod:OnUnitTooltip(tooltip)
    local _, unit = tooltip:GetUnit()
    if not unit then return end
    -- In arena the unit token (and its data) can be secret; passing it to
    -- UnitGUID and friends errors. Bail out for secret units.
    if JugoUI.Util.IsSecret(unit) then return end

    -- Prevent duplicate processing using tooltip's frame reference
    local tooltipKey = tostring(tooltip) .. "_" .. (UnitGUID(unit) or "")
    if tooltipProcessed[tooltipKey] then return end
    tooltipProcessed[tooltipKey] = true

    -- Clean up old entries after a short delay
    C_Timer.After(0.5, function()
        tooltipProcessed[tooltipKey] = nil
    end)

    -- Set border color based on unit
    local r, g, b = 0.15, 0.15, 0.2

    if UnitIsPlayer(unit) then
        local _, class = UnitClass(unit)
        if class then
            local color = JugoUI.Util.ClassColorTable(class)
            if color then
                r, g, b = color.r, color.g, color.b
            end
        end
    else
        local reaction = JugoUI.Util.Plain(UnitReaction(unit, "player"))  -- secret for enemies in arena
        if reaction then
            if reaction >= 5 then
                r, g, b = 0.2, 0.8, 0.2  -- Friendly
            elseif reaction == 4 then
                r, g, b = 1, 1, 0  -- Neutral
            else
                r, g, b = 0.8, 0.2, 0.2  -- Hostile
            end
        end
    end

    -- Apply class/reaction colored border
    local classBorder = self.db and self.db.classBorder ~= false
    if classBorder then
        if tooltip.NineSlice then
            tooltip.NineSlice:SetBorderColor(r, g, b, 1)
        end
        if tooltip.JugoGlow then
            tooltip.JugoGlow:SetBackdropBorderColor(r * 0.6, g * 0.6, b * 0.6, 0.5)
        end
    end

    -- Health as a number. Enemy health is a SECRET value in arena/M+, so both
    -- values are plained first and the line is skipped when unreadable.
    if self.db and self.db.showHealthValue ~= false then
        local cur = JugoUI.Util.Plain(UnitHealth(unit))
        local max = JugoUI.Util.Plain(UnitHealthMax(unit))
        if cur and max and max > 0 then
            local fmt = AbbreviateNumbers or tostring
            tooltip:AddLine(format("%s: %s / %s (%d%%)",
                _G.HEALTH or "Health", fmt(cur), fmt(max), math.floor(cur / max * 100 + 0.5)),
                0.8, 0.8, 0.8)
        end
    end

    -- Realm of cross-realm players (UnitName returns nil realm for own realm)
    if self.db and self.db.showRealm ~= false and JugoUI.Util.Plain(UnitIsPlayer(unit)) then
        local _, realm = UnitName(unit)
        realm = JugoUI.Util.Plain(realm)
        if realm and realm ~= "" then
            tooltip:AddLine(realm, 0.6, 0.6, 0.6)
        end
    end

    -- Only add extra info for players
    if not UnitIsPlayer(unit) then
        -- For non-players, just show target if enabled
        local showTarget = self.db and self.db.showTarget ~= false
        if showTarget then
            local targetUnit = unit .. "target"
            if UnitExists(targetUnit) then
                local targetName = UnitName(targetUnit)
                -- 12.0.7: another unit's target name/identity can be SECRET (PvP
                -- restriction). Skip the line rather than testing secret booleans
                -- (taints) or printing a secret string.
                if targetName and not JugoUI.Util.IsSecret(targetName) then
                    local targetColor = "|cffffffff"
                    if JugoUI.Util.Plain(UnitIsPlayer(targetUnit)) then
                        local _, targetClass = UnitClass(targetUnit)
                        if targetClass then
                            local color = JugoUI.Util.ClassColorTable(targetClass)
                            if color then
                                targetColor = format("|cff%02x%02x%02x", color.r * 255, color.g * 255, color.b * 255)
                            end
                        end
                    end
                    if JugoUI.Util.Plain(UnitIsUnit(targetUnit, "player")) then
                        targetColor = "|cffff0000"
                        targetName = targetName .. " |cffff0000<YOU>|r"
                    end
                    tooltip:AddLine(format("Target: %s%s|r", targetColor, targetName))
                end
            end
        end
        tooltip:Show()
        return
    end

    -- Settings
    local showTarget = self.db and self.db.showTarget ~= false
    local showIlvl = self.db and self.db.showIlvl
    local showSpec = self.db and self.db.showSpec
    local showMplus = self.db and self.db.showMplus ~= false
    local showPvP = self.db and self.db.showPvP ~= false

    -- Only show self-only info for the player unit (Plain-guard: comparing an
    -- enemy player to "player" can be a secret boolean in 12.0.7 -> would taint)
    if JugoUI.Util.Plain(UnitIsUnit(unit, "player")) then
        -- Item level (only for self)
        if showIlvl then
            local _, ilvl = GetAverageItemLevel()
            if ilvl and ilvl > 0 then
                tooltip:AddLine(format("Item Level: |cff00ff00%d|r", math.floor(ilvl)))
            end
        end

        -- Spec (only for self)
        if showSpec then
            local specIndex = GetSpecialization()
            if specIndex then
                local _, name = GetSpecializationInfo(specIndex)
                if name then
                    tooltip:AddLine(format("Spec: |cff00ff00%s|r", name))
                end
            end
        end

        -- M+ Rating (only for self)
        if showMplus then
            if C_ChallengeMode and C_ChallengeMode.GetOverallDungeonScore then
                local mplusRating = C_ChallengeMode.GetOverallDungeonScore() or 0
                if mplusRating > 0 then
                    local color = C_ChallengeMode.GetDungeonScoreRarityColor and C_ChallengeMode.GetDungeonScoreRarityColor(mplusRating)
                    if color then
                        tooltip:AddLine(format("M+ Rating: |cff%02x%02x%02x%d|r", color.r * 255, color.g * 255, color.b * 255, mplusRating))
                    else
                        tooltip:AddLine(format("M+ Rating: |cff00ff00%d|r", mplusRating))
                    end
                end
            end
        end

        -- Highest PvP Rating (only for self)
        if showPvP then
            local highestRating, bracketName = GetHighestPvPRating()
            if highestRating > 0 then
                local ratingColor = GetRatingColor(highestRating)
                tooltip:AddLine(format("PvP: %s%d|r |cff888888(%s)|r", ratingColor, highestRating, bracketName))
            end
        end
    end

    -- Target (for all players)
    if showTarget then
        local targetUnit = unit .. "target"
        if UnitExists(targetUnit) then
            local targetName = UnitName(targetUnit)
            if targetName and not JugoUI.Util.IsSecret(targetName) then
                local targetColor = "|cffffffff"
                if JugoUI.Util.Plain(UnitIsPlayer(targetUnit)) then
                    local _, targetClass = UnitClass(targetUnit)
                    if targetClass then
                        local color = JugoUI.Util.ClassColorTable(targetClass)
                        if color then
                            targetColor = format("|cff%02x%02x%02x", color.r * 255, color.g * 255, color.b * 255)
                        end
                    end
                end
                local isYou = UnitIsUnit(targetUnit, "player")
                if not JugoUI.Util.IsSecret(isYou) and isYou then
                    targetColor = "|cffff0000"
                    targetName = targetName .. " |cffff0000<YOU>|r"
                end
                tooltip:AddLine(format("Target: %s%s|r", targetColor, targetName))
            end
        end
    end

    tooltip:Show()
end

-- On item tooltip
function TooltipMod:OnItemTooltip(tooltip)
    local _, link = tooltip:GetItem()
    if not link then return end

    -- Set border to item quality color (the feature ran unconditionally before,
    -- ignoring its own setting)
    local quality = select(3, GetItemInfo(link))
    if self.db and self.db.itemBorder == false then quality = nil end
    if quality and quality > 1 then
        local r, g, b = GetItemQualityColor(quality)
        if tooltip.NineSlice then
            tooltip.NineSlice:SetBorderColor(r, g, b, 1)
        end
        if tooltip.JugoGlow then
            tooltip.JugoGlow:SetBackdropBorderColor(r * 0.5, g * 0.5, b * 0.5, 0.5)
        end
    end

    -- Show item level in tooltip (only for actual equipment)
    local showIlvl = self.db and self.db.showIlvl
    if showIlvl then
        -- Check if item is actual wearable equipment
        local _, _, _, itemEquipLoc, _, classID = GetItemInfoInstant(link)
        local isEquipment = false

        -- Only show ilvl for Weapons (classID 2) and Armor (classID 4) with valid slots
        if (classID == 2 or classID == 4) and itemEquipLoc and itemEquipLoc ~= "" then
            local validSlots = {
                INVTYPE_HEAD = true, INVTYPE_NECK = true, INVTYPE_SHOULDER = true,
                INVTYPE_CHEST = true, INVTYPE_ROBE = true, INVTYPE_WAIST = true,
                INVTYPE_LEGS = true, INVTYPE_FEET = true, INVTYPE_WRIST = true,
                INVTYPE_HAND = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true,
                INVTYPE_CLOAK = true, INVTYPE_WEAPON = true, INVTYPE_SHIELD = true,
                INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true,
                INVTYPE_WEAPONOFFHAND = true, INVTYPE_HOLDABLE = true,
                INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true,
            }
            if validSlots[itemEquipLoc] then
                isEquipment = true
            end
        end

        if isEquipment then
            local itemLevel = C_Item and C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(link)
            if not itemLevel then
                itemLevel = select(4, GetItemInfo(link))
            end
            if itemLevel and itemLevel > 1 then
                -- Check if item level is already shown (to avoid duplicates)
                local foundIlvl = false
                for i = 2, tooltip:NumLines() do
                    local line = _G[tooltip:GetName() .. "TextLeft" .. i]
                    if line then
                        local text = line:GetText()
                        if text and text:find("Item Level") then
                            foundIlvl = true
                            break
                        end
                    end
                end
                if not foundIlvl then
                    tooltip:AddLine(format("|cff00ff00Item Level:|r %d", itemLevel), 1, 1, 1)
                end
            end
        end
    end
end

-- On spell tooltip
function TooltipMod:OnSpellTooltip(tooltip)
    -- Add a subtle blue border for spell tooltips
    if tooltip.NineSlice then
        tooltip.NineSlice:SetBorderColor(0.3, 0.5, 0.8, 1)
    end
    if tooltip.JugoGlow then
        tooltip.JugoGlow:SetBackdropBorderColor(0.15, 0.25, 0.4, 0.5)
    end
end

-- Combat handler
function TooltipMod:OnCombatStart()
    local hideInCombat = self.db and self.db.hideInCombat
    if hideInCombat then
        GameTooltip:Hide()
    end
end
