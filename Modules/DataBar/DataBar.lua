-- JugoUI DataBar — movable bar of data texts (Gold, Durability, FPS, Latency,
-- Bags, Friends, Guild, Time, Coords). Each segment has a tooltip and a click
-- action. Self-contained successor to the old InfoBar.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local DataBar = {}
JugoUI.DataBar = DataBar

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = "Fonts\\FRIZQT__.TTF"

local defaults = {
    enabled = true,
    width = 560,
    height = 24,
    fontSize = 12,
    bgAlpha = 0.85,
    -- which segments are on
    showGold = true, showDurability = true, showFPS = true, showLatency = true,
    showBags = true, showFriends = true, showGuild = true, showTime = true,
    showCoords = true,
}

function DataBar:GetSetting(key)
    if JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.databar then
        local v = JugoUI.db.profile.databar[key]
        if v ~= nil then return v end
    end
    return defaults[key]
end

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
    text = function() return string.format("%d|cff888888fps|r", math.floor(GetFramerate() + 0.5)) end,
    tip = function() GameTooltip:AddLine("Bildrate") end,
}
SEG.latency = {
    key = "showLatency",
    text = function()
        local _, _, home, world = GetNetStats()
        local ms = math.max(home or 0, world or 0)
        local r, g = 1, 1
        if ms > 250 then r, g = 1, 0.2 elseif ms > 120 then g = 0.6 end
        return string.format("|cff%02x%02x40%d|r|cff888888ms|r", r * 255, g * 255, ms)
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
        return string.format("%d|cff888888/%d|r", free, total)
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
        return string.format("%d|cff888888 Fr.|r", online + bn)
    end,
    tip = function() GameTooltip:AddLine("Freunde online") end,
    onClick = function() ToggleFriendsFrame() end,
}
SEG.guild = {
    key = "showGuild", icon = "Interface\\Icons\\Achievement_GuildPerk_HappyHour",
    text = function()
        if not IsInGuild() then return "|cff888888-|r" end
        local _, online = GetNumGuildMembers()
        return string.format("%d|cff888888 Gilde|r", online or 0)
    end,
    tip = function() GameTooltip:AddLine("Gilde online") end,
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

function DataBar:CreateBar()
    if self.bar then return self.bar end
    local tr, tg, tb = Util.GetThemeColor()

    local bar = CreateFrame("Frame", "JugoUI_DataBar", UIParent, "BackdropTemplate")
    bar:SetSize(self:GetSetting("width"), self:GetSetting("height"))
    bar:SetFrameStrata("MEDIUM")
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)

    local pos = JugoUI.db and JugoUI.db.profile.databar and JugoUI.db.profile.databar.position
    if pos then bar:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    -- Sit below the XP/Rep bar (which is now at the very top edge) so they don't overlap.
    else bar:SetPoint("TOP", UIParent, "TOP", 0, -26) end

    -- Clean look: plain dark fill only. No shadow/glow edge (it tiled into an
    -- ugly repeating border on a thin bar), no hard border.
    bar:SetBackdrop(nil)
    local fill = bar:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(0.05, 0.055, 0.065, self:GetSetting("bgAlpha"))
    bar.fill = fill

    -- drag (unlock via right-click anywhere when not locked, or always with shift)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function(s) if IsShiftKeyDown() then s:StartMoving() end end)
    bar:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local p, _, rp, x, y = s:GetPoint()
        JugoUI.db.profile.databar = JugoUI.db.profile.databar or {}
        JugoUI.db.profile.databar.position = { p, rp, x, y }
    end)

    bar.segments = {}
    self.bar = bar
    self:BuildSegments()
    return bar
end

function DataBar:BuildSegments()
    local bar = self.bar
    local fs = self:GetSetting("fontSize")
    for _, seg in pairs(bar.segments) do seg:Hide() end
    wipe(bar.segments)
    bar.order = {}

    for _, id in ipairs(ORDER) do
        local def = SEG[id]
        if def and self:GetSetting(def.key) ~= false then
            local seg = CreateFrame("Button", nil, bar)
            seg:SetHeight(bar:GetHeight())

            local icon
            if def.icon then
                icon = seg:CreateTexture(nil, "ARTWORK")
                icon:SetSize(fs + 1, fs + 1)
                icon:SetPoint("LEFT", 0, 0)
                icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                icon:SetTexture(def.icon)
                seg.icon = icon
            end
            local txt = seg:CreateFontString(nil, "OVERLAY")
            txt:SetFont(FONT, fs, "OUTLINE")
            txt:SetPoint("LEFT", icon or seg, icon and "RIGHT" or "LEFT", icon and 4 or 0, 0)
            txt:SetTextColor(0.92, 0.93, 0.97)
            seg.txt = txt
            seg.def = def

            seg:SetScript("OnEnter", function(s)
                GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
                if def.tip then def.tip(s) end
                GameTooltip:AddLine("|cff666666Shift+Ziehen zum Verschieben|r")
                GameTooltip:Show()
                s.txt:SetTextColor(1, 1, 1)
            end)
            seg:SetScript("OnLeave", function(s) GameTooltip:Hide(); s.txt:SetTextColor(0.92, 0.93, 0.97) end)
            if def.onClick then seg:SetScript("OnClick", def.onClick) end
            seg:RegisterForDrag("LeftButton")
            seg:SetScript("OnDragStart", function() if IsShiftKeyDown() then bar:StartMoving() end end)
            seg:SetScript("OnDragStop", function() bar:GetScript("OnDragStop")(bar) end)

            bar.segments[id] = seg
            bar.order[#bar.order + 1] = seg
        end
    end
end

-- Pack segments left->right by their real content width, with even gaps, then
-- size the bar to fit. Called after text is refreshed so widths are current.
function DataBar:Layout()
    local bar = self.bar
    if not bar or not bar.order then return end
    local fs = self:GetSetting("fontSize")
    local PAD = 18           -- gap between segments
    local SIDE = 14          -- left/right inner margin
    local x = SIDE
    for _, seg in ipairs(bar.order) do
        if seg:IsShown() then
            local w = seg.txt:GetStringWidth() + (seg.icon and (fs + 1 + 4) or 0)
            seg:SetWidth(w)
            seg:ClearAllPoints()
            seg:SetPoint("LEFT", bar, "LEFT", x, 0)
            x = x + w + PAD
        end
    end
    local total = math.max(120, x - PAD + SIDE)
    bar:SetWidth(total)
end

function DataBar:UpdateAll()
    if not self.bar then return end
    for _, seg in pairs(self.bar.segments) do
        local ok, text = pcall(seg.def.text)
        seg.txt:SetText(ok and text or "")
        seg:SetShown(ok and text ~= nil)
    end
    self:Layout()
end

function DataBar:ApplySettings()
    if not self.bar then return end
    self.bar:SetHeight(self:GetSetting("height"))
    if self.bar.fill then self.bar.fill:SetColorTexture(0.05, 0.055, 0.065, self:GetSetting("bgAlpha")) end
    self:BuildSegments()
    self:UpdateAll()
    self.bar:SetShown(self:GetSetting("enabled") ~= false)
end

function DataBar:Initialize()
    if self.initialized then return end
    if not (JugoUI.db and JugoUI.db.profile) then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true
    if self:GetSetting("enabled") == false then return end

    self:CreateBar()
    self:UpdateAll()

    C_Timer.NewTicker(1, function() DataBar:UpdateAll() end)

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_MONEY")
    ev:RegisterEvent("UPDATE_INVENTORY_DURABILITY")
    ev:RegisterEvent("BAG_UPDATE")
    ev:SetScript("OnEvent", function() DataBar:UpdateAll() end)
end

local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("DataBar", DataBar)
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        RegisterModule()
        DataBar:Initialize()
    end)
end)
