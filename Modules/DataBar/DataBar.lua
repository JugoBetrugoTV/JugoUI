-- JugoUI DataBar -- movable bar of data texts (Gold, Durability, FPS, Latency,
-- Bags, Friends, Guild, Time, Coords). Each segment has a tooltip and a click
-- action. Self-contained successor to the old InfoBar.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local DataBar = JugoUI.Core:CreateModule("DataBar", true)
JugoUI.DataBar = DataBar

local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local TEXT_COLOR = { 0.90, 0.92, 0.95 }
local MUTED = "|cff8089a0"   -- units and labels: quieter than the values

DataBar.defaults = {
    enabled = true,
    width = 560,
    height = 24,
    fontSize = 12,
    bgAlpha = 0.85,
    -- which segments are on
    showGold = true, showDurability = true, showFPS = true, showLatency = true,
    showBags = true, showFriends = true, showGuild = true, showTime = true,
    showCoords = true,
    showIcons = false,      -- text only; the old stock icons look dated
}

local function money(copper)
    local g = floor(copper / 10000)
    local s = floor((copper % 10000) / 100)
    local c = copper % 100
    if g > 0 then return string.format("%s|cffffd700g|r %d|cffc7c7cfs|r", BreakUpLargeNumbers(g), s) end
    if s > 0 then return string.format("%d|cffc7c7cfs|r %d|cffeda55fc|r", s, c) end
    return string.format("%d|cffeda55fc|r", c)
end

-- ---- segment definitions: text(), tooltip(self), onClick ----
local SEG = {}

SEG.gold = {
    key = "showGold", icon = "Interface\\MoneyFrame\\UI-GoldIcon",
    text = function() return money(GetMoney()) end,
    tip = function() GameTooltip:AddLine("Gold") end,
}
SEG.durability = {
    key = "showDurability", icon = "Interface\\Icons\\Trade_BlackSmithing",
    text = function()
        local low = 100
        for slot = 1, 18 do
            local c, m = GetInventoryItemDurability(slot)
            if c and m and m > 0 then low = math.min(low, math.floor(c / m * 100)) end
        end
        local r, g = 1, 1
        if low < 25 then r, g = 1, 0.2 elseif low < 50 then g = 0.6 end
        return string.format("|cff%02x%02x40%d%%|r", r * 255, g * 255, low)
    end,
    tip = function()
        GameTooltip:AddLine("Haltbarkeit")
        for slot = 1, 18 do
            local c, m = GetInventoryItemDurability(slot)
            if c and m and m > 0 and c / m < 1 then
                local link = GetInventoryItemLink("player", slot)
                if link then GameTooltip:AddDoubleLine(link, string.format("%d%%", math.floor(c / m * 100)), 1, 1, 1) end
            end
        end
    end,
    onClick = function() ToggleCharacter("PaperDollFrame") end,
}
SEG.fps = {
    key = "showFPS",
    text = function() return string.format("%d|cff8089a0fps|r", math.floor(GetFramerate() + 0.5)) end,
    tip = function() GameTooltip:AddLine("Bildrate") end,
}
SEG.latency = {
    key = "showLatency",
    text = function()
        local _, _, home, world = GetNetStats()
        local ms = math.max(home or 0, world or 0)
        local r, g = 1, 1
        if ms > 250 then r, g = 1, 0.2 elseif ms > 120 then g = 0.6 end
        return string.format("|cff%02x%02x40%d|r|cff8089a0ms|r", r * 255, g * 255, ms)
    end,
    tip = function()
        local _, _, home, world = GetNetStats()
        GameTooltip:AddLine("Latenz")
        GameTooltip:AddDoubleLine("Home:", (home or 0) .. " ms", 1, 1, 1)
        GameTooltip:AddDoubleLine("World:", (world or 0) .. " ms", 1, 1, 1)
    end,
}
SEG.bags = {
    key = "showBags", icon = "Interface\\Icons\\INV_Misc_Bag_08",
    text = function()
        local free, total = 0, 0
        for bag = 0, NUM_BAG_SLOTS do
            local f = C_Container.GetContainerNumFreeSlots(bag)
            local s = C_Container.GetContainerNumSlots(bag)
            free = free + (f or 0); total = total + (s or 0)
        end
        return string.format("%d|cff8089a0/%d|r", free, total)
    end,
    tip = function() GameTooltip:AddLine("Freie Taschenplätze") end,
    onClick = function() ToggleAllBags() end,
}
SEG.friends = {
    key = "showFriends", icon = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend",
    text = function()
        local online = (C_FriendList.GetNumOnlineFriends and C_FriendList.GetNumOnlineFriends()) or 0
        local bn = 0
        if BNGetNumFriends then local _, n = BNGetNumFriends(); bn = n or 0 end
        return string.format("%d|cff8089a0 Fr.|r", online + bn)
    end,
    tip = function() GameTooltip:AddLine(JugoUI.T("Freunde online")) end,
    onClick = function() ToggleFriendsFrame() end,
}
SEG.guild = {
    key = "showGuild", icon = "Interface\\Icons\\Achievement_GuildPerk_HappyHour",
    text = function()
        if not IsInGuild() then return "|cff8089a0-|r" end
        local _, online = GetNumGuildMembers()
        return string.format(JugoUI.T("%d|cff8089a0 Gilde|r"), online or 0)
    end,
    tip = function() GameTooltip:AddLine(JugoUI.T("Gilde online")) end,
    onClick = function() if ToggleGuildFrame then ToggleGuildFrame() end end,
}
SEG.time = {
    key = "showTime",
    text = function()
        local h, m = GetGameTime()
        return string.format("%02d:%02d", h, m)
    end,
    tip = function()
        GameTooltip:AddLine("Zeit")
        local d = C_DateAndTime.GetCurrentCalendarTime()
        if d then GameTooltip:AddLine(string.format("%02d.%02d.%d", d.monthDay, d.month, d.year), 1, 1, 1) end
    end,
    onClick = function() if ToggleCalendar then ToggleCalendar() end end,
}
SEG.coords = {
    key = "showCoords",
    text = function()
        local map = C_Map.GetBestMapForUnit("player")
        if not map then return "--" end
        local pos = C_Map.GetPlayerMapPosition(map, "player")
        if not pos then return "--" end
        return string.format("%.0f, %.0f", pos.x * 100, pos.y * 100)
    end,
    tip = function() GameTooltip:AddLine(GetZoneText() or "") end,
}

-- Display order
local ORDER = { "gold", "durability", "bags", "fps", "latency", "friends", "guild", "coords", "time" }

function DataBar:Build()
    if self.bar then return self.bar end

    local bar = CreateFrame("Frame", "JugoUI_DataBar", UIParent, "BackdropTemplate")
    bar:SetSize(self:GetSetting("width"), self:GetSetting("height"))
    bar:SetFrameStrata("MEDIUM")
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)

    local pos = self:GetSetting("position")
    if type(pos) == "table" and pos[1] then
        bar:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        -- Sit below the XP/Rep bar (at the very top edge) so they don't overlap.
        bar:SetPoint("TOP", UIParent, "TOP", 0, -26)
    end

    -- Flat fill with a 1px hairline (no glow edge: it tiled badly on a thin bar).
    bar:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = JugoUI.Px(1) })
    bar:SetBackdropBorderColor(1, 1, 1, 0.08)
    bar.dividers = {}

    -- Shift+drag moves the bar (also from any segment, see BuildSegments).
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function(frame)
        if IsShiftKeyDown() then frame:StartMoving() end
    end)
    bar:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint()
        x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
        DataBar:SetSetting("position", { point, relativePoint, x, y })
    end)

    bar.segments = {}
    bar.order = {}
    self.bar = bar
    return bar
end

function DataBar:StyleBar()
    local bar = self.bar
    bar:SetHeight(self:GetSetting("height"))
    bar:SetBackdropColor(0.065, 0.069, 0.078, self:GetSetting("bgAlpha"))
end

function DataBar:BuildSegments()
    local bar = self.bar
    local size = self:GetSetting("fontSize")

    for _, seg in pairs(bar.segments) do seg:Hide() end
    wipe(bar.segments)
    wipe(bar.order)

    for _, id in ipairs(ORDER) do
        local def = SEG[id]
        if def and self:GetSetting(def.key) ~= false then
            local seg = CreateFrame("Button", nil, bar)
            seg:SetHeight(bar:GetHeight())

            if def.icon and self:GetSetting("showIcons") then
                seg.icon = seg:CreateTexture(nil, "ARTWORK")
                seg.icon:SetSize(size + 1, size + 1)   -- (icons are optional)
                seg.icon:SetPoint("LEFT", 0, 0)
                seg.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                seg.icon:SetTexture(def.icon)
            end
            seg.txt = seg:CreateFontString(nil, "OVERLAY")
            seg.txt:SetFont(FONT, size + 1, "")
            seg.txt:SetShadowOffset(1, -1)
            seg.txt:SetShadowColor(0, 0, 0, 0.9)
            if seg.icon then
                seg.txt:SetPoint("LEFT", seg.icon, "RIGHT", 4, 0)
            else
                seg.txt:SetPoint("LEFT", seg, "LEFT", 0, 0)
            end
            seg.txt:SetTextColor(unpack(TEXT_COLOR))
            seg.def = def

            seg:SetScript("OnEnter", function(frame)
                GameTooltip:SetOwner(frame, "ANCHOR_BOTTOM")
                if def.tip then def.tip(frame) end
                GameTooltip:AddLine(JugoUI.T("|cff666666Shift+Ziehen zum Verschieben|r"))
                GameTooltip:Show()
                frame.txt:SetTextColor(1, 1, 1)
            end)
            seg:SetScript("OnLeave", function(frame)
                GameTooltip:Hide()
                frame.txt:SetTextColor(unpack(TEXT_COLOR))
            end)
            if def.onClick then seg:SetScript("OnClick", def.onClick) end
            seg:RegisterForDrag("LeftButton")
            seg:SetScript("OnDragStart", function()
                if IsShiftKeyDown() then bar:StartMoving() end
            end)
            seg:SetScript("OnDragStop", function() bar:GetScript("OnDragStop")(bar) end)

            bar.segments[id] = seg
            bar.order[#bar.order + 1] = seg
        end
    end
end

-- Pack segments left->right by their real content width with even gaps, then
-- size the bar to fit. Called after the texts are refreshed so widths are current.
function DataBar:Layout()
    local bar = self.bar
    if not bar then return end
    local size = self:GetSetting("fontSize")
    local GAP, SIDE = 20, 14
    local x = SIDE
    local shown = 0
    for _, seg in ipairs(bar.order) do
        if seg:IsShown() then
            local w = seg.txt:GetStringWidth() + (seg.icon and (size + 1 + 4) or 0)
            seg:SetWidth(w)
            seg:ClearAllPoints()
            seg:SetPoint("LEFT", bar, "LEFT", x, 0)
            -- a hairline between two segments, centred in the gap
            if shown > 0 then
                local div = bar.dividers[shown]
                if not div then
                    div = bar:CreateTexture(nil, "ARTWORK")
                    div:SetSize(JugoUI.Px(1), 10)
                    bar.dividers[shown] = div
                end
                div:ClearAllPoints()
                div:SetPoint("CENTER", bar, "LEFT", x - GAP / 2, 0)
                div:SetColorTexture(1, 1, 1, 0.10)
                div:Show()
            end
            shown = shown + 1
            x = x + w + GAP
        end
    end
    for i = math.max(shown, 1), #bar.dividers do bar.dividers[i]:Hide() end
    bar:SetWidth(math.max(120, x - GAP + SIDE))
end

function DataBar:UpdateAll()
    self.dirty = false
    if not self.bar then return end
    for _, seg in pairs(self.bar.segments) do
        local ok, text = pcall(seg.def.text)
        seg.txt:SetText(ok and text or "")
        seg:SetShown(ok and text ~= nil)
    end
    self:Layout()
end

-- BAG_UPDATE & co. fire in bursts: refresh once per burst.
function DataBar:QueueUpdate()
    if self.dirty then return end
    self.dirty = true
    C_Timer.After(0.2, function()
        if self.dirty and self.ticker then self:UpdateAll() end
    end)
end

function DataBar:Refresh()
    if not self.bar then return end
    self:StyleBar()
    self:BuildSegments()
    self:UpdateAll()
end

function DataBar:OnEnable()
    self:Build()
    self.bar:Show()
    self:Refresh()

    self:RegisterEvent("PLAYER_MONEY", "QueueUpdate")
    self:RegisterEvent("UPDATE_INVENTORY_DURABILITY", "QueueUpdate")
    self:RegisterEvent("BAG_UPDATE", "QueueUpdate")

    -- FPS / latency / time / coordinates have no event: poll once a second, but
    -- only while the bar exists and is enabled.
    self.ticker = C_Timer.NewTicker(1, function() self:UpdateAll() end)
end

function DataBar:OnDisable()
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
    if self.bar then self.bar:Hide() end
end

function DataBar:OnUpdate()
    self:Refresh()
end

-- Called by the config widgets.
function DataBar:ApplySettings()
    if self:Sync() then self:Refresh() end
end
