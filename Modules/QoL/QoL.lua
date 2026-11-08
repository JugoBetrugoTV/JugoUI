-- JugoUI Quality of Life
-- Leatrix Plus-style convenience features

local ADDON_NAME, JugoUI = ...

local QoL = JugoUI.Core:CreateModule("QoL")
JugoUI.QoL = QoL

-- Register module immediately (not in OnInitialize!)
JugoUI.Core:RegisterModule("QoL", QoL)

local Util = JugoUI.Util

-- Initialize the module
function QoL:OnInitialize()
    self.db = JugoUI.db.profile.qol
end

-- Enable the module
function QoL:OnEnable()
    self.enabled = true

    -- Apply all QoL features
    self:SetupAutoRepair()
    self:SetupAutoSellJunk()
    self:SetupFastLoot()
    self:SetupAutoAccept()
    self:SetupCameraFeatures()
    self:SetupEasyDelete()
    self:SetupMiscFeatures()
    self:SetupAutoDuel()
    self:SetupAutoRelease()
    self:SetupWhisperInvite()
    self:SetupAutoQuest()
    self:SetupCoordinates()
    self:SetupItemLevelDisplay()
    self:SetupEnhancedTradeSkill()
    -- Note: Info Display is now handled by the InfoBar module

    JugoUI.Util.Debug("QoL module enabled")
end

-- Disable the module
function QoL:OnDisable()
    self.enabled = false
    JugoUI.Util.Debug("QoL module disabled")
end

-- Update the module
function QoL:OnUpdate()
    self.db = JugoUI.db.profile.qol
end

-- Apply settings (called from Config)
function QoL:ApplySettings()
    self.db = JugoUI.db.profile.qol
    if not self.db then return end

    -- Re-apply camera settings (can be changed at runtime)
    self:SetupCameraFeatures()
end

-- Auto repair at vendors
function QoL:SetupAutoRepair()
    local eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("MERCHANT_SHOW")

    eventFrame:SetScript("OnEvent", function()
        if not self.db.autoRepair then return end

        local repairCost, canRepair = GetRepairAllCost()
        if canRepair and repairCost > 0 then
            local money = GetMoney()

            -- Try guild repair first if enabled
            if self.db.useGuildRepair and IsInGuild() then
                local guildBankMoney = GetGuildBankWithdrawMoney()
                if guildBankMoney == -1 or guildBankMoney >= repairCost then
                    RepairAllItems(true)
                    Util.Print("Repaired using guild funds: " .. Util.FormatMoney(repairCost))
                    return
                end
            end

            -- Use own money
            if money >= repairCost then
                RepairAllItems(false)
                Util.Print("Repaired: " .. Util.FormatMoney(repairCost))
            end
        end
    end)
end

-- Auto sell junk
function QoL:SetupAutoSellJunk()
    local eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("MERCHANT_SHOW")

    eventFrame:SetScript("OnEvent", function()
        if not self.db.autoSellJunk then return end

        local totalValue = 0

        for bag = 0, NUM_BAG_SLOTS do
            local numSlots = C_Container.GetContainerNumSlots(bag)
            for slot = 1, numSlots do
                local itemInfo = C_Container.GetContainerItemInfo(bag, slot)
                if itemInfo and itemInfo.quality == 0 then -- Poor quality
                    local itemLink = C_Container.GetContainerItemLink(bag, slot)
                    if itemLink then
                        local _, _, _, _, _, _, _, _, _, _, itemSellPrice = GetItemInfo(itemLink)
                        if itemSellPrice and itemSellPrice > 0 then
                            totalValue = totalValue + (itemSellPrice * itemInfo.stackCount)
                            C_Container.UseContainerItem(bag, slot)
                        end
                    end
                end
            end
        end

        if totalValue > 0 then
            Util.Print("Sold junk for: " .. Util.FormatMoney(totalValue))
        end
    end)
end

-- Fast loot
function QoL:SetupFastLoot()
    local eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("LOOT_READY")

    eventFrame:SetScript("OnEvent", function(_, event, autoLoot)
        if not self.db.fastLoot then return end

        if GetCVarBool("autoLootDefault") ~= autoLoot then
            for i = GetNumLootItems(), 1, -1 do
                LootSlot(i)
            end
        end
    end)
end

-- Auto accept features
function QoL:SetupAutoAccept()
    local eventFrame = CreateFrame("Frame")

    -- Auto accept resurrect
    eventFrame:RegisterEvent("RESURRECT_REQUEST")
    -- Auto accept summon
    eventFrame:RegisterEvent("CONFIRM_SUMMON")
    -- Auto accept invites (from friends/guild)
    eventFrame:RegisterEvent("PARTY_INVITE_REQUEST")

    eventFrame:SetScript("OnEvent", function(_, event, ...)
        if event == "RESURRECT_REQUEST" then
            if self.db.autoAcceptResurrect then
                local name = ...
                C_Timer.After(1, function()
                    if StaticPopup_Visible("RESURRECT") then
                        AcceptResurrect()
                        StaticPopup_Hide("RESURRECT")
                        Util.Print("Auto-accepted resurrect from " .. name)
                    end
                end)
            end
        elseif event == "CONFIRM_SUMMON" then
            if self.db.autoAcceptSummon then
                C_Timer.After(1, function()
                    if StaticPopup_Visible("CONFIRM_SUMMON") then
                        C_SummonInfo.ConfirmSummon()
                        StaticPopup_Hide("CONFIRM_SUMMON")
                        Util.Print("Auto-accepted summon")
                    end
                end)
            end
        elseif event == "PARTY_INVITE_REQUEST" then
            if self.db.autoAcceptInvites then
                local name = ...
                -- Only accept from friends or guild members
                if C_FriendList.IsFriend(name) or (IsInGuild() and UnitIsInMyGuild(name)) then
                    AcceptGroup()
                    StaticPopup_Hide("PARTY_INVITE")
                    Util.Print("Auto-accepted invite from " .. name)
                end
            end
        end
    end)
end

-- Camera features
function QoL:SetupCameraFeatures()
    -- Max camera distance
    if self.db.maxCameraDistance then
        SetCVar("cameraDistanceMaxZoomFactor", 2.6)
    end

    -- Faster camera zoom
    if self.db.fasterCamera then
        SetCVar("cameraZoomSpeed", 50)
    end
end

-- Easy delete (no typing DELETE)
function QoL:SetupEasyDelete()
    if not self.db.easyDelete then return end

    -- Hook the delete confirmation
    hooksecurefunc("DeleteCursorItem", function()
        -- This is already called, item is deleted
    end)

    -- Make it easier to delete by auto-filling DELETE
    local deleteFrame = CreateFrame("Frame")
    deleteFrame:RegisterEvent("DELETE_ITEM_CONFIRM")

    deleteFrame:SetScript("OnEvent", function()
        if StaticPopup1EditBox:IsShown() then
            StaticPopup1EditBox:SetText(DELETE_ITEM_CONFIRM_STRING)
        end
    end)
end

-- Miscellaneous features
function QoL:SetupMiscFeatures()
    -- Skip cinematics
    if self.db.skipCinematics then
        local movieFrame = CreateFrame("Frame")
        movieFrame:RegisterEvent("CINEMATIC_START")
        movieFrame:RegisterEvent("PLAY_MOVIE")

        movieFrame:SetScript("OnEvent", function(_, event)
            if event == "CINEMATIC_START" then
                CinematicFrame_CancelCinematic()
            elseif event == "PLAY_MOVIE" then
                MovieFrame:Hide()
            end
        end)
    end

    -- Hide talking head
    if JugoUI.db.profile.general.hideTalkingHead then
        if TalkingHeadFrame then
            TalkingHeadFrame:UnregisterAllEvents()
            TalkingHeadFrame:Hide()
        end

        local hideTalkingHead = CreateFrame("Frame")
        hideTalkingHead:RegisterEvent("ADDON_LOADED")
        hideTalkingHead:SetScript("OnEvent", function(_, _, addon)
            if addon == "Blizzard_TalkingHeadUI" then
                TalkingHeadFrame:UnregisterAllEvents()
                TalkingHeadFrame:Hide()
            end
        end)
    end

    -- Hide error frame if enabled
    if JugoUI.db.profile.general.hideErrorFrame then
        UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
    end

    -- Auto screenshot on achievement
    if self.db.autoScreenshotAchievement then
        local achieveFrame = CreateFrame("Frame")
        achieveFrame:RegisterEvent("ACHIEVEMENT_EARNED")
        achieveFrame:SetScript("OnEvent", function()
            C_Timer.After(1, function()
                Screenshot()
            end)
        end)
    end

    -- Mute annoying sounds
    if self.db.muteAnnoyingSounds then
        self:MuteSounds()
    end

    -- Move player frame in combat allowed
    self:SetupMoveFrames()
end

-- Mute specific annoying sounds
function QoL:MuteSounds()
    local sounds = {
        -- Peons
        "Sound\\Creature\\Peon\\PeonReady1.ogg",
        "Sound\\Creature\\Peon\\PeonWhat1.ogg",
        "Sound\\Creature\\Peon\\PeonWhat2.ogg",
        "Sound\\Creature\\Peon\\PeonWhat3.ogg",
        "Sound\\Creature\\Peon\\PeonWhat4.ogg",
        "Sound\\Creature\\Peon\\PeonYes1.ogg",
        "Sound\\Creature\\Peon\\PeonYes2.ogg",
        "Sound\\Creature\\Peon\\PeonYes3.ogg",
        "Sound\\Creature\\Peon\\PeonYes4.ogg",
        -- Train sets
        "Sound\\Spells\\TrainRef.ogg",
    }

    for _, sound in ipairs(sounds) do
        MuteSoundFile(sound)
    end
end

-- Setup movable frames
function QoL:SetupMoveFrames()
    -- Allow moving frames out of combat
    local movableFrames = {
        PlayerFrame,
        TargetFrame,
        FocusFrame,
        MinimapCluster,
    }

    for _, frame in ipairs(movableFrames) do
        if frame then
            frame:SetMovable(true)
            frame:SetUserPlaced(true)
            frame:EnableMouse(true)
            frame:RegisterForDrag("LeftButton")

            frame:SetScript("OnDragStart", function(self)
                if not InCombatLockdown() then
                    self:StartMoving()
                end
            end)

            frame:SetScript("OnDragStop", function(self)
                self:StopMovingOrSizing()
            end)
        end
    end
end

-- Combat start handler
function QoL:OnCombatStart()
    -- Disable certain features during combat
end

-- Combat end handler
function QoL:OnCombatEnd()
    -- Re-enable features after combat
end

-- Auto decline duels
function QoL:SetupAutoDuel()
    if not self.db.autoDeclineDuels then return end

    local duelFrame = CreateFrame("Frame")
    duelFrame:RegisterEvent("DUEL_REQUESTED")
    duelFrame:SetScript("OnEvent", function(_, event, requester)
        CancelDuel()
        StaticPopup_Hide("DUEL_REQUESTED")
        Util.Print("Auto-declined duel from " .. (requester or "unknown"))
    end)
end

-- Auto release spirit in battlegrounds
function QoL:SetupAutoRelease()
    if not self.db.autoReleaseBG then return end

    local releaseFrame = CreateFrame("Frame")
    releaseFrame:RegisterEvent("PLAYER_DEAD")
    releaseFrame:SetScript("OnEvent", function()
        -- Only in battlegrounds/arenas
        local _, instanceType = IsInInstance()
        if instanceType == "pvp" or instanceType == "arena" then
            C_Timer.After(0.5, function()
                if UnitIsDeadOrGhost("player") then
                    RepopMe()
                end
            end)
        end
    end)
end

-- Whisper invite (whisper "inv" to invite)
function QoL:SetupWhisperInvite()
    if not self.db.whisperInvite then return end

    local inviteFrame = CreateFrame("Frame")
    inviteFrame:RegisterEvent("CHAT_MSG_WHISPER")
    inviteFrame:SetScript("OnEvent", function(_, event, message, sender)
        if message and message:lower() == "inv" then
            -- Clean sender name (remove realm)
            local cleanName = sender:match("([^%-]+)")
            if cleanName then
                C_PartyInfo.InviteUnit(cleanName)
                Util.Print("Invited " .. cleanName .. " (whisper request)")
            end
        end
    end)
end

-- NOTE: Info Display is now handled by the separate InfoBar module
-- This function is kept for backwards compatibility but does nothing
function QoL:SetupInfoDisplay()
    -- Deprecated - see InfoBar module
    return
end

-- Auto quest handling
function QoL:SetupAutoQuest()
    if not self.db.autoQuest then return end

    local questFrame = CreateFrame("Frame")
    questFrame:RegisterEvent("QUEST_DETAIL")
    questFrame:RegisterEvent("QUEST_PROGRESS")
    questFrame:RegisterEvent("QUEST_COMPLETE")
    questFrame:RegisterEvent("GOSSIP_SHOW")

    questFrame:SetScript("OnEvent", function(_, event)
        if event == "QUEST_DETAIL" then
            -- Auto accept quests
            if QuestGetAutoAccept and QuestGetAutoAccept() then
                CloseQuest()
            else
                AcceptQuest()
            end
        elseif event == "QUEST_PROGRESS" then
            -- Auto complete quests if all items are gathered
            if IsQuestCompletable() then
                CompleteQuest()
            end
        elseif event == "QUEST_COMPLETE" then
            -- Auto turn in quest (pick first reward if multiple)
            local numRewards = GetNumQuestChoices()
            if numRewards == 0 then
                GetQuestReward()
            elseif numRewards == 1 then
                GetQuestReward(1)
            end
            -- If multiple rewards, let user choose
        elseif event == "GOSSIP_SHOW" then
            -- Auto-pick up available quests
            local numActiveQuests = C_GossipInfo.GetNumActiveQuests()
            local numAvailableQuests = C_GossipInfo.GetNumAvailableQuests()

            local activeQuests = C_GossipInfo.GetActiveQuests()
            for _, quest in ipairs(activeQuests) do
                if quest.isComplete then
                    C_GossipInfo.SelectActiveQuest(quest.questID)
                end
            end

            local availableQuests = C_GossipInfo.GetAvailableQuests()
            for _, quest in ipairs(availableQuests) do
                if not quest.isLegendary then
                    C_GossipInfo.SelectAvailableQuest(quest.questID)
                end
            end
        end
    end)
end

-- Coordinates display on minimap
-- NOTE: Disabled - Minimap module already shows coordinates in info bar
function QoL:SetupCoordinates()
    -- Coordinates are now handled by the Minimap module's info bar
    -- This function is kept for backwards compatibility but does nothing
    return
end

-- Item level, durability, and enchant display in character sheet
function QoL:SetupItemLevelDisplay()
    if not self.db.showItemLevel then return end

    -- Equipment slots (all except shirt and tabard)
    local equipmentSlots = {
        [1] = true, [2] = true, [3] = true, [5] = true, [6] = true, [7] = true,
        [8] = true, [9] = true, [10] = true, [11] = true, [12] = true,
        [13] = true, [14] = true, [15] = true, [16] = true, [17] = true,
    }

    -- Slots that have durability
    local durabilitySlots = {
        [1] = true, [3] = true, [5] = true, [6] = true, [7] = true,
        [8] = true, [9] = true, [10] = true, [16] = true, [17] = true,
    }

    -- Hide ALL Blizzard durability elements
    local function HideBlizzardDurability()
        -- Hide the floating durability frame (minimap area).
        -- DurabilityFrame is an Edit Mode system frame: Hide/SetScale/SetPoint on
        -- it run Blizzard's layout chain (objective tracker -> MawBuffs aura query)
        -- under JugoUI's taint, which 12.1 turns into a flood of "Auras cannot be
        -- accessed when secret while tainted by 'JugoUI'" errors -- and this ran on
        -- every equipment/durability event. Alpha is pure drawing with no layout,
        -- so make it invisible that way, once, and keep it invisible on re-show.
        if DurabilityFrame and not DurabilityFrame.jugoHidden then
            DurabilityFrame.jugoHidden = true
            DurabilityFrame:SetAlpha(0)
            DurabilityFrame:HookScript("OnShow", function(self) self:SetAlpha(0) end)
        end

        -- Hide individual durability slots on paper doll
        local durSlots = {
            "HeadSlot", "ShoulderSlot", "ChestSlot", "WaistSlot",
            "LegsSlot", "FeetSlot", "WristSlot", "HandsSlot",
            "MainHandSlot", "SecondaryHandSlot"
        }

        for _, slotName in ipairs(durSlots) do
            local durFrame = _G["Character" .. slotName .. "Durability"]
            if durFrame then
                durFrame:Hide()
                durFrame:SetAlpha(0)
                durFrame:SetScript("OnShow", function(self) self:Hide() end)
            end
        end

        -- Also hide the durability text on the paper doll frame
        if CharacterStatsPane then
            -- Try to hide any durability-related elements
            for _, child in ipairs({CharacterStatsPane:GetChildren()}) do
                if child.leftLabel and child.leftLabel:GetText() then
                    local txt = child.leftLabel:GetText()
                    if txt and (string.find(txt, "Durability") or string.find(txt, "Haltbarkeit")) then
                        child:Hide()
                    end
                end
            end
        end

        -- Hide PaperDollFrame durability section if exists
        if PaperDollFrame then
            local durSection = PaperDollFrame.EquipmentManagerPane and
                              PaperDollFrame.EquipmentManagerPane.DurabilityFrame
            if durSection then
                durSection:Hide()
                durSection:SetAlpha(0)
            end
        end
    end

    -- Create overlays on slot
    local function CreateSlotOverlay(slot, slotID)
        local slotFrame = _G[slot]
        if not slotFrame then return end
        if slotFrame.JugoSetup then return end
        slotFrame.JugoSetup = true

        -- Item level at top
        if equipmentSlots[slotID] then
            local ilvlText = slotFrame:CreateFontString(nil, "OVERLAY")
            ilvlText:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
            ilvlText:SetPoint("TOP", slotFrame, "TOP", 0, -2)
            ilvlText:SetTextColor(1, 1, 0.8)
            slotFrame.JugoIlvl = ilvlText
        end

        -- Durability at bottom (small, inside item)
        if durabilitySlots[slotID] then
            local durText = slotFrame:CreateFontString(nil, "OVERLAY")
            durText:SetFont("Fonts\\FRIZQT__.TTF", 8, "OUTLINE")
            durText:SetPoint("BOTTOM", slotFrame, "BOTTOM", 0, 1)
            slotFrame.JugoDur = durText
        end
    end

    -- Update slot info
    local function UpdateSlotInfo(slot, slotID)
        local slotFrame = _G[slot]
        if not slotFrame then return end

        local itemLink = GetInventoryItemLink("player", slotID)

        -- Update item level
        if slotFrame.JugoIlvl and equipmentSlots[slotID] then
            if itemLink then
                local ilvl = GetDetailedItemLevelInfo(itemLink)
                if ilvl and ilvl > 0 then
                    slotFrame.JugoIlvl:SetText(ilvl)
                    -- Color based on quality
                    local _, _, quality = GetItemInfo(itemLink)
                    if quality then
                        local r, g, b = GetItemQualityColor(quality)
                        slotFrame.JugoIlvl:SetTextColor(r, g, b)
                    end
                    slotFrame.JugoIlvl:Show()
                else
                    slotFrame.JugoIlvl:Hide()
                end
            else
                slotFrame.JugoIlvl:Hide()
            end
        end

        -- Update durability (live tracking)
        if slotFrame.JugoDur and durabilitySlots[slotID] then
            local current, maximum = GetInventoryItemDurability(slotID)
            if current and maximum and maximum > 0 then
                local pct = math.floor((current / maximum) * 100)
                slotFrame.JugoDur:SetText(pct .. "%")

                if pct == 100 then
                    slotFrame.JugoDur:SetTextColor(0.3, 1, 0.3)
                elseif pct > 50 then
                    slotFrame.JugoDur:SetTextColor(0.5, 1, 0.5)
                elseif pct > 25 then
                    slotFrame.JugoDur:SetTextColor(1, 0.8, 0)
                else
                    slotFrame.JugoDur:SetTextColor(1, 0.3, 0.3)
                end
                slotFrame.JugoDur:Show()
            else
                slotFrame.JugoDur:Hide()
            end
        end
    end

    local slots = {
        {"CharacterHeadSlot", 1},
        {"CharacterNeckSlot", 2},
        {"CharacterShoulderSlot", 3},
        {"CharacterBackSlot", 15},
        {"CharacterChestSlot", 5},
        {"CharacterWristSlot", 9},
        {"CharacterHandsSlot", 10},
        {"CharacterWaistSlot", 6},
        {"CharacterLegsSlot", 7},
        {"CharacterFeetSlot", 8},
        {"CharacterFinger0Slot", 11},
        {"CharacterFinger1Slot", 12},
        {"CharacterTrinket0Slot", 13},
        {"CharacterTrinket1Slot", 14},
        {"CharacterMainHandSlot", 16},
        {"CharacterSecondaryHandSlot", 17},
    }

    local eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:RegisterEvent("UPDATE_INVENTORY_DURABILITY")
    eventFrame:RegisterEvent("MERCHANT_CLOSED")  -- After repair

    eventFrame:SetScript("OnEvent", function(_, event)
        HideBlizzardDurability()
        for _, slotData in ipairs(slots) do
            CreateSlotOverlay(slotData[1], slotData[2])
            UpdateSlotInfo(slotData[1], slotData[2])
        end
    end)

    -- Hook CharacterFrame show
    if CharacterFrame then
        CharacterFrame:HookScript("OnShow", function()
            HideBlizzardDurability()
            for _, slotData in ipairs(slots) do
                CreateSlotOverlay(slotData[1], slotData[2])
                UpdateSlotInfo(slotData[1], slotData[2])
            end
        end)
    end

    -- Also hide durability on PaperDollFrame show
    if PaperDollFrame then
        PaperDollFrame:HookScript("OnShow", function()
            HideBlizzardDurability()
        end)
    end

    -- Also update on a timer when character frame is visible (for live durability)
    local updateTimer = CreateFrame("Frame")
    updateTimer.elapsed = 0
    updateTimer:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = self.elapsed + elapsed
        if self.elapsed >= 1 then
            self.elapsed = 0
            if CharacterFrame and CharacterFrame:IsShown() then
                for _, slotData in ipairs(slots) do
                    UpdateSlotInfo(slotData[1], slotData[2])
                end
            end
        end
    end)
end

-- Enhanced tradeskill (auto-confirm on craft)
function QoL:SetupEnhancedTradeSkill()
    if not self.db.enhancedTradeskill then return end

    -- Skip the "Create All" confirmation
    local craftFrame = CreateFrame("Frame")
    craftFrame:RegisterEvent("TRADE_SKILL_SHOW")

    craftFrame:SetScript("OnEvent", function()
        if StaticPopupDialogs and StaticPopupDialogs["CRAFTING_QUEUE_FULL"] then
            StaticPopupDialogs["CRAFTING_QUEUE_FULL"].OnAccept = function()
                -- Auto accept
            end
        end
    end)
end
