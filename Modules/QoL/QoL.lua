-- JugoUI Quality of Life -- small automations and conveniences:
-- vendor (repair / junk), loot, quests, invites and summons, duels, cinematics,
-- camera, item level + durability on the character sheet.
--
-- Every event is registered while the module is on and each feature checks its
-- own setting when the event fires, so a checkbox takes effect immediately and
-- never needs a /reload. Features that change Blizzard state (camera CVars, the
-- error frame, sounds) are reverted when their option or the module goes off.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local QoL = JugoUI.Core:CreateModule("QoL", true)
JugoUI.QoL = QoL

QoL.defaults = {
    enabled = true,
    autoRepair = true,
    useGuildRepair = true,
    autoSellJunk = true,
    fastLoot = true,
    easyDelete = true,
    autoQuest = false,
    autoAcceptResurrect = true,
    autoAcceptSummon = true,
    autoAcceptInvites = false,
    autoDeclineDuels = false,
    autoReleaseBG = false,
    whisperInvite = false,
    showItemLevel = true,
    maxCameraDistance = true,
    fasterCamera = true,
    skipCinematics = true,
    moveFrames = false,             -- drag Blizzard's player / target / focus frames
    autoScreenshotAchievement = false,
    muteAnnoyingSounds = false,
}

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"

local function Say(...)
    Util.Print(...)
end

local function Plain(value, fallback)
    return Util.Plain(value) or fallback
end

local function QualityColor(quality)
    local fn = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor
    if fn then return fn(quality) end
    return 1, 1, 1
end

local function General(key)
    local general = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.general
    return general and general[key]
end

-- ---- vendor -------------------------------------------------------------------------------
function QoL:SellJunk()
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local total = 0
    local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == Enum.ItemQuality.Poor and not info.hasNoValue and not info.isLocked then
                local price = info.hyperlink and select(11, getInfo(info.hyperlink))
                if price and price > 0 then
                    total = total + price * (info.stackCount or 1)
                    C_Container.UseContainerItem(bag, slot)
                end
            end
        end
    end
    if total > 0 then Say("Sold junk for: " .. Util.FormatMoney(total)) end
end

function QoL:Repair()
    if CanMerchantRepair and not CanMerchantRepair() then return end
    local cost, canRepair = GetRepairAllCost()
    if not canRepair or not cost or cost <= 0 then return end

    if self:GetSetting("useGuildRepair") and IsInGuild()
        and CanGuildBankRepair and CanGuildBankRepair() then
        local allowance = GetGuildBankWithdrawMoney()
        if allowance == -1 or allowance >= cost then
            RepairAllItems(true)
            -- The guild bank may be empty: check, then fall back to our own gold.
            C_Timer.After(0.5, function()
                local left = GetRepairAllCost()
                if left and left > 0 then
                    if GetMoney() >= left then
                        RepairAllItems(false)
                        Say("Repaired: " .. Util.FormatMoney(left))
                    end
                else
                    Say("Repaired using guild funds: " .. Util.FormatMoney(cost))
                end
            end)
            return
        end
    end

    if GetMoney() >= cost then
        RepairAllItems(false)
        Say("Repaired: " .. Util.FormatMoney(cost))
    end
end

function QoL:OnMerchantShow()
    -- Selling first leaves more gold for the repair.
    if self:GetSetting("autoSellJunk") then self:SellJunk() end
    if self:GetSetting("autoRepair") then self:Repair() end
end

-- ---- loot / delete ------------------------------------------------------------------------
function QoL:OnLootReady(_, autoLoot)
    if not self:GetSetting("fastLoot") then return end
    -- LOOT_READY can fire twice for one corpse.
    local now = GetTime()
    if self.lastLoot and now - self.lastLoot < 0.3 then return end
    self.lastLoot = now

    if autoLoot == nil then
        autoLoot = GetCVarBool("autoLootDefault") ~= IsModifiedClick("AUTOLOOTTOGGLE")
    end
    if not autoLoot then return end
    for i = GetNumLootItems(), 1, -1 do LootSlot(i) end
end

function QoL:OnDeleteConfirm()
    if not self:GetSetting("easyDelete") then return end
    local dialog = StaticPopup_FindVisible
        and (StaticPopup_FindVisible("DELETE_GOOD_ITEM") or StaticPopup_FindVisible("DELETE_ITEM"))
    local box = dialog and (dialog.editBox or dialog.EditBox) or _G.StaticPopup1EditBox
    if box and box:IsShown() and DELETE_ITEM_CONFIRM_STRING then
        box:SetText(DELETE_ITEM_CONFIRM_STRING)
    end
end

-- ---- accept / decline ---------------------------------------------------------------------
function QoL:OnResurrectRequest(_, name)
    if not self:GetSetting("autoAcceptResurrect") then return end
    C_Timer.After(1, function()
        if StaticPopup_Visible("RESURRECT") then
            AcceptResurrect()
            StaticPopup_Hide("RESURRECT")
            Say("Auto-accepted resurrect from " .. Plain(name, "?"))
        end
    end)
end

function QoL:OnConfirmSummon()
    if not self:GetSetting("autoAcceptSummon") then return end
    C_Timer.After(1, function()
        if StaticPopup_Visible("CONFIRM_SUMMON") then
            C_SummonInfo.ConfirmSummon()
            StaticPopup_Hide("CONFIRM_SUMMON")
            Say("Auto-accepted summon")
        end
    end)
end

-- Friends (character or Battle.net) and guild members only.
local function IsTrustedInviter(name, guid)
    if guid then
        if C_FriendList and C_FriendList.IsFriend and C_FriendList.IsFriend(guid) then return true end
        if C_BattleNet and C_BattleNet.GetAccountInfoByGUID and C_BattleNet.GetAccountInfoByGUID(guid) then return true end
        if IsGuildMember and IsGuildMember(guid) then return true end
    end
    if name then
        if C_FriendList and C_FriendList.GetFriendInfo and C_FriendList.GetFriendInfo(name) then return true end
        if IsInGuild() and C_GuildInfo and C_GuildInfo.MemberExistsByName
            and C_GuildInfo.MemberExistsByName(name) then
            return true
        end
    end
    return false
end

function QoL:OnPartyInvite(_, name, _, _, guid)
    if not self:GetSetting("autoAcceptInvites") then return end
    name, guid = Util.Plain(name), Util.Plain(guid)
    if not name or not IsTrustedInviter(name, guid) then return end
    AcceptGroup()
    StaticPopup_Hide("PARTY_INVITE")
    Say("Auto-accepted invite from " .. name)
end

function QoL:OnDuelRequested(_, requester)
    if not self:GetSetting("autoDeclineDuels") then return end
    CancelDuel()
    StaticPopup_Hide("DUEL_REQUESTED")
    Say("Auto-declined duel from " .. Plain(requester, "unknown"))
end

function QoL:OnPlayerDead()
    if not self:GetSetting("autoReleaseBG") then return end
    local _, instanceType = IsInInstance()
    if instanceType ~= "pvp" and instanceType ~= "arena" then return end
    C_Timer.After(0.5, function()
        if UnitIsDeadOrGhost("player") then RepopMe() end
    end)
end

-- Whisper "inv" to get invited.
function QoL:OnWhisper(_, message, sender)
    if not self:GetSetting("whisperInvite") then return end
    if Util.IsSecret(message) or Util.IsSecret(sender) then return end
    if type(message) ~= "string" or type(sender) ~= "string" then return end
    if message:lower() ~= "inv" then return end
    -- Only a leader / assistant can invite once we are in a group.
    if IsInGroup() and not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then return end
    C_PartyInfo.InviteUnit(sender)
    Say("Invited " .. sender .. " (whisper request)")
end

-- ---- quests -------------------------------------------------------------------------------
-- Hold Shift to handle a quest yourself.
function QoL:QuestAutomation()
    return self:GetSetting("autoQuest") and not IsShiftKeyDown()
end

function QoL:OnQuestDetail()
    if not self:QuestAutomation() then return end
    if QuestGetAutoAccept and QuestGetAutoAccept() then CloseQuest() else AcceptQuest() end
end

function QoL:OnQuestProgress()
    if self:QuestAutomation() and IsQuestCompletable() then CompleteQuest() end
end

function QoL:OnQuestComplete()
    if not self:QuestAutomation() then return end
    -- With several rewards the player chooses.
    local choices = GetNumQuestChoices()
    if choices == 0 then GetQuestReward(0) elseif choices == 1 then GetQuestReward(1) end
end

-- One quest per gossip window: the next GOSSIP_SHOW continues the chain.
function QoL:OnGossipShow()
    if not self:QuestAutomation() or not C_GossipInfo then return end
    for _, quest in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
        if quest.isComplete then
            C_GossipInfo.SelectActiveQuest(quest.questID)
            return
        end
    end
    for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
        if not quest.isLegendary then
            C_GossipInfo.SelectAvailableQuest(quest.questID)
            return
        end
    end
end

-- ---- cinematics / talking head / screenshots ----------------------------------------------------
function QoL:OnCinematicStart()
    if self:GetSetting("skipCinematics") and CinematicFrame_CancelCinematic then
        CinematicFrame_CancelCinematic()
    end
end

function QoL:OnPlayMovie()
    if self:GetSetting("skipCinematics") and _G.MovieFrame then
        _G.MovieFrame:Hide()
    end
end

function QoL:OnAchievement()
    if not self:GetSetting("autoScreenshotAchievement") then return end
    C_Timer.After(1, Screenshot)
end

-- Hiding the talking head can't be undone without a /reload (its events go away).
function QoL:ApplyTalkingHead()
    if not General("hideTalkingHead") then return end
    local frame = _G.TalkingHeadFrame
    if frame and not frame.jugoSilenced then
        frame.jugoSilenced = true
        frame:UnregisterAllEvents()
        frame:Hide()
    end
end

function QoL:OnAddonLoaded(_, addon)
    if addon == "Blizzard_TalkingHeadUI" then self:ApplyTalkingHead() end
end

function QoL:ApplyErrorFrame()
    local frame = _G.UIErrorsFrame
    if not frame then return end
    self.errorsHidden = (self.active and General("hideErrorFrame")) and true or false
    if self.errorsHidden then
        frame:UnregisterEvent("UI_ERROR_MESSAGE")
    else
        frame:RegisterEvent("UI_ERROR_MESSAGE")
    end
end

-- ---- camera ---------------------------------------------------------------------------------------
-- Sets the CVar while the option is on. When it goes off (or the module does) the
-- CVar returns to Blizzard's default, but only if it still holds our value.
local function ApplyCVar(name, enabled, value)
    if enabled then
        Util.SetCVar(name, value)
    elseif math.abs((tonumber(GetCVar(name)) or 0) - value) < 0.001 then
        Util.SetCVar(name, GetCVarDefault(name))
    end
end

function QoL:ApplyCamera()
    local on = self.active
    ApplyCVar("cameraDistanceMaxZoomFactor", on and self:GetSetting("maxCameraDistance"), 2.6)
    ApplyCVar("cameraZoomSpeed", on and self:GetSetting("fasterCamera"), 50)
end

-- ---- sounds ---------------------------------------------------------------------------------------
local ANNOYING_SOUNDS = {
    "Sound\\Creature\\Peon\\PeonReady1.ogg",
    "Sound\\Creature\\Peon\\PeonWhat1.ogg", "Sound\\Creature\\Peon\\PeonWhat2.ogg",
    "Sound\\Creature\\Peon\\PeonWhat3.ogg", "Sound\\Creature\\Peon\\PeonWhat4.ogg",
    "Sound\\Creature\\Peon\\PeonYes1.ogg", "Sound\\Creature\\Peon\\PeonYes2.ogg",
    "Sound\\Creature\\Peon\\PeonYes3.ogg", "Sound\\Creature\\Peon\\PeonYes4.ogg",
    "Sound\\Spells\\TrainRef.ogg",
}

function QoL:ApplySounds()
    local mute = self.active and self:GetSetting("muteAnnoyingSounds")
    if (mute and true or false) == (self.soundsMuted or false) then return end
    self.soundsMuted = mute and true or false
    local fn = mute and MuteSoundFile or UnmuteSoundFile
    if not fn then return end
    for _, file in ipairs(ANNOYING_SOUNDS) do fn(file) end
end

-- ---- movable Blizzard frames (opt-in) ----------------------------------------------------------
-- Off by default: dragging Blizzard's secure unit frames is fragile and the
-- JugoUI unit frames normally replace them.
function QoL:ApplyMoveFrames()
    if not (self.active and self:GetSetting("moveFrames")) then return end
    for _, name in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame", "MinimapCluster" }) do
        local frame = _G[name]
        if frame and not frame.jugoMovable then
            frame.jugoMovable = true
            frame:SetMovable(true)
            frame:EnableMouse(true)
            frame:RegisterForDrag("LeftButton")
            frame:HookScript("OnDragStart", function(f)
                if self.active and self:GetSetting("moveFrames") and not InCombatLockdown() then
                    f.jugoMoving = true
                    f:StartMoving()
                end
            end)
            frame:HookScript("OnDragStop", function(f)
                if not f.jugoMoving then return end
                f.jugoMoving = false
                f:StopMovingOrSizing()
                f:SetUserPlaced(true)
            end)
        end
    end
end

-- ---- character sheet: item level + durability ---------------------------------------------------
local OVERLAY_SLOTS = {
    { "CharacterHeadSlot", 1 }, { "CharacterNeckSlot", 2 }, { "CharacterShoulderSlot", 3 },
    { "CharacterBackSlot", 15 }, { "CharacterChestSlot", 5 }, { "CharacterWristSlot", 9 },
    { "CharacterHandsSlot", 10 }, { "CharacterWaistSlot", 6 }, { "CharacterLegsSlot", 7 },
    { "CharacterFeetSlot", 8 }, { "CharacterFinger0Slot", 11 }, { "CharacterFinger1Slot", 12 },
    { "CharacterTrinket0Slot", 13 }, { "CharacterTrinket1Slot", 14 },
    { "CharacterMainHandSlot", 16 }, { "CharacterSecondaryHandSlot", 17 },
}
local DURABILITY_SLOTS = {
    [1] = true, [3] = true, [5] = true, [6] = true, [7] = true,
    [8] = true, [9] = true, [10] = true, [16] = true, [17] = true,
}

local function BuildOverlay(slotFrame, slotID)
    if slotFrame.jugoIlvl then return end
    slotFrame.jugoIlvl = slotFrame:CreateFontString(nil, "OVERLAY")
    slotFrame.jugoIlvl:SetFont(FONT, 11, "OUTLINE")
    slotFrame.jugoIlvl:SetPoint("TOP", slotFrame, "TOP", 0, -2)
    if DURABILITY_SLOTS[slotID] then
        slotFrame.jugoDur = slotFrame:CreateFontString(nil, "OVERLAY")
        slotFrame.jugoDur:SetFont(FONT, 9, "OUTLINE")
        slotFrame.jugoDur:SetPoint("BOTTOM", slotFrame, "BOTTOM", 0, 1)
    end
end

local function UpdateOverlay(slotFrame, slotID)
    local link = GetInventoryItemLink("player", slotID)
    local levelOf = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
    local level = link and levelOf and levelOf(link)
    if level and level > 0 then
        local quality = GetInventoryItemQuality("player", slotID)
        local r, g, b = 1, 1, 0.8
        if quality then r, g, b = QualityColor(quality) end
        slotFrame.jugoIlvl:SetTextColor(r, g, b)
        slotFrame.jugoIlvl:SetText(level)
        slotFrame.jugoIlvl:Show()
    else
        slotFrame.jugoIlvl:Hide()
    end

    if slotFrame.jugoDur then
        local current, maximum = GetInventoryItemDurability(slotID)
        if current and maximum and maximum > 0 then
            local pct = math.floor(current / maximum * 100)
            if pct == 100 then slotFrame.jugoDur:SetTextColor(0.3, 1, 0.3)
            elseif pct > 50 then slotFrame.jugoDur:SetTextColor(0.5, 1, 0.5)
            elseif pct > 25 then slotFrame.jugoDur:SetTextColor(1, 0.8, 0)
            else slotFrame.jugoDur:SetTextColor(1, 0.3, 0.3) end
            slotFrame.jugoDur:SetText(pct .. "%")
            slotFrame.jugoDur:Show()
        else
            slotFrame.jugoDur:Hide()
        end
    end
end

-- The floating durability figure is made invisible with alpha only: Hide /
-- SetPoint on an Edit Mode frame would run Blizzard's layout chain under our
-- taint (flood of "Auras cannot be accessed when secret" errors on 12.1).
function QoL:ApplyDurabilityFrame()
    local frame = _G.DurabilityFrame
    if not frame then return end
    if not frame.jugoHooked then
        frame.jugoHooked = true
        frame:HookScript("OnShow", function(f)
            if self.hideDurability then f:SetAlpha(0) end
        end)
    end
    self.hideDurability = self.active and self:GetSetting("showItemLevel") and true or false
    frame:SetAlpha(self.hideDurability and 0 or 1)
end

function QoL:UpdateOverlays()
    local show = self.active and self:GetSetting("showItemLevel")
    for _, entry in ipairs(OVERLAY_SLOTS) do
        local slotFrame = _G[entry[1]]
        if slotFrame then
            if show then
                BuildOverlay(slotFrame, entry[2])
                UpdateOverlay(slotFrame, entry[2])
            elseif slotFrame.jugoIlvl then
                slotFrame.jugoIlvl:Hide()
                if slotFrame.jugoDur then slotFrame.jugoDur:Hide() end
            end
        end
    end
    self:ApplyDurabilityFrame()
end

function QoL:OnGearChanged()
    if self.active and self:GetSetting("showItemLevel") and _G.CharacterFrame and _G.CharacterFrame:IsShown() then
        self:UpdateOverlays()
    end
end

function QoL:HookCharacterFrame()
    local frame = _G.CharacterFrame
    if not frame or self.characterHooked then return end
    self.characterHooked = true
    frame:HookScript("OnShow", function()
        if self.active then self:UpdateOverlays() end
    end)
end

-- ---- lifecycle ----------------------------------------------------------------------------------------
function QoL:ApplyAll()
    self:ApplyCamera()
    self:ApplyErrorFrame()
    self:ApplyTalkingHead()
    self:ApplySounds()
    self:ApplyMoveFrames()
    self:HookCharacterFrame()
    self:UpdateOverlays()
end

function QoL:OnEnable()
    self.active = true

    self:RegisterEventSafe("MERCHANT_SHOW", "OnMerchantShow")
    self:RegisterEventSafe("LOOT_READY", "OnLootReady")
    self:RegisterEventSafe("DELETE_ITEM_CONFIRM", "OnDeleteConfirm")
    self:RegisterEventSafe("RESURRECT_REQUEST", "OnResurrectRequest")
    self:RegisterEventSafe("CONFIRM_SUMMON", "OnConfirmSummon")
    self:RegisterEventSafe("PARTY_INVITE_REQUEST", "OnPartyInvite")
    self:RegisterEventSafe("DUEL_REQUESTED", "OnDuelRequested")
    self:RegisterEventSafe("PLAYER_DEAD", "OnPlayerDead")
    self:RegisterEventSafe("CHAT_MSG_WHISPER", "OnWhisper")
    self:RegisterEventSafe("QUEST_DETAIL", "OnQuestDetail")
    self:RegisterEventSafe("QUEST_PROGRESS", "OnQuestProgress")
    self:RegisterEventSafe("QUEST_COMPLETE", "OnQuestComplete")
    self:RegisterEventSafe("GOSSIP_SHOW", "OnGossipShow")
    self:RegisterEventSafe("CINEMATIC_START", "OnCinematicStart")
    self:RegisterEventSafe("PLAY_MOVIE", "OnPlayMovie")
    self:RegisterEventSafe("ACHIEVEMENT_EARNED", "OnAchievement")
    self:RegisterEventSafe("ADDON_LOADED", "OnAddonLoaded")
    self:RegisterEventSafe("PLAYER_EQUIPMENT_CHANGED", "OnGearChanged")
    self:RegisterEventSafe("UPDATE_INVENTORY_DURABILITY", "OnGearChanged")
    self:RegisterEventSafe("MERCHANT_CLOSED", "OnGearChanged")
    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "ApplyAll")

    self:ApplyAll()
    Util.Debug("QoL module enabled")
end

function QoL:OnDisable()
    self.active = false
    self:ApplyCamera()
    self:ApplyErrorFrame()
    self:ApplySounds()
    self:UpdateOverlays()
    Util.Debug("QoL module disabled")
end

function QoL:OnUpdate()
    if self.active then self:ApplyAll() end
end

-- Called by the config widgets that change something visible at once.
function QoL:ApplySettings()
    if self:Sync() then self:ApplyAll() end
end
