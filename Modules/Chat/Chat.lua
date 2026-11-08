-- JugoUI Chat v3 — fully CUSTOM chat window
-- This is NOT Blizzard's chat window anymore:
--   * own movable/resizable panel with its own message display
--     (ScrollingMessageFrames that mirror WoW's hidden chat engine)
--   * own tab row (built from the WoW chat windows, rendered by us)
--   * own left icon rail (bell / sound / channels / search / copy / settings)
--   * edit box docked into the panel footer
-- WoW's ChatFrames keep running INVISIBLY underneath as the message engine
-- (routing, channels, history), so chat itself can never break.

local ADDON_NAME, JugoUI = ...

local ChatMod = {}
JugoUI.Chat = ChatMod

local WHITE = "Interface\\Buttons\\WHITE8X8"
local NUM = _G.NUM_CHAT_WINDOWS or 10
local RAIL_W, HEADER_H, FOOTER_H = 30, 26, 30

local defaults = {
    enabled        = true,
    fontSize       = 13,
    bgAlpha        = 0.9,
    messageSpacing = 4,
    classColors    = true,
    timestamps     = true,
    urlLinks       = true,
    watermark      = true,
    win            = nil, -- { point, x, y, w, h }
}

local function ThemeColor() return JugoUI.Util.GetThemeColor() end
local function Font() return (JugoUI.Media and JugoUI.Media.fonts and JugoUI.Media.fonts.normal) or "Fonts\\FRIZQT__.TTF" end

-- ============================================================
-- Initialize
-- ============================================================
function ChatMod:Initialize()
    if self.initialized then return end
    if not JugoUI.db or not JugoUI.db.profile then
        C_Timer.After(0.5, function() self:Initialize() end)
        return
    end
    self.initialized = true

    JugoUI.db.profile.chat = JugoUI.db.profile.chat or {}
    self.db = JugoUI.db.profile.chat
    for k, v in pairs(defaults) do
        if self.db[k] == nil then self.db[k] = v end
    end
    if not self.db.enabled then return end

    self:SetupClassColors()
    self:SetupTimestamps()
    self:HideBlizzardChat()
    self:BuildWindow()
    self:BuildTabs()
    self:SelectTab(1)

    -- New/closed chat windows -> rebuild our tab row
    if not self._hooked then
        self._hooked = true
        hooksecurefunc("FCF_OpenNewWindow", function()
            C_Timer.After(0.1, function()
                ChatMod:HideBlizzardChat()
                ChatMod:BuildTabs()
            end)
        end)
        hooksecurefunc("FCF_Close", function()
            C_Timer.After(0.1, function() ChatMod:BuildTabs() end)
        end)
        -- Re-assert everything after loading screens (FCF restores its layout)
        local pew = CreateFrame("Frame")
        pew:RegisterEvent("PLAYER_ENTERING_WORLD")
        pew:SetScript("OnEvent", function()
            C_Timer.After(0.5, function()
                ChatMod:HideBlizzardChat()
                ChatMod:AnchorEditBox()
                ChatMod:BuildTabs()
            end)
        end)
    end
end

-- ============================================================
-- Blizzard chat: keep it RUNNING but fully invisible
-- ============================================================
-- Pin a frame's alpha to 0 permanently. A one-shot SetAlpha(0) is NOT enough:
-- Blizzard's FCF fading (mouse-over, whisper tab-flash, dock updates) keeps
-- restoring the alpha, which made the old Blizzard chat "ghost" through behind
-- the custom window. The hook re-zeroes it every time something raises it.
local function PinAlphaZero(frame)
    if not frame or frame._jugoAlphaPin then
        if frame then frame:SetAlpha(0) end
        return
    end
    frame._jugoAlphaPin = true
    frame:SetAlpha(0)
    hooksecurefunc(frame, "SetAlpha", function(f, a)
        if a and a > 0 and not f._jugoAllowAlpha then
            f._jugoAllowAlpha = true
            f:SetAlpha(0)
            f._jugoAllowAlpha = nil
        end
    end)
end

function ChatMod:HideBlizzardChat()
    for i = 1, NUM do
        local cf = _G["ChatFrame" .. i]
        if cf then
            PinAlphaZero(cf)
            cf:EnableMouse(false)
            cf:EnableMouseWheel(false)
            cf:SetClampedToScreen(false)
        end
        local tab = _G["ChatFrame" .. i .. "Tab"]
        if tab then
            PinAlphaZero(tab)
            tab:EnableMouse(false)
        end
        local bf = _G["ChatFrame" .. i .. "ButtonFrame"]
        if bf then PinAlphaZero(bf); bf:EnableMouse(false) end
    end
    for _, b in pairs({ ChatFrameMenuButton, ChatFrameChannelButton, QuickJoinToastButton,
                        _G.GeneralDockManager }) do
        if b then PinAlphaZero(b); b:EnableMouse(false) end
    end
end

-- ============================================================
-- The custom window
-- ============================================================
function ChatMod:BuildWindow()
    if self.win then return end
    local tr, tg, tb = ThemeColor()
    local alpha = self.db.bgAlpha or 0.9

    local win = CreateFrame("Frame", "JugoUI_ChatWindow", UIParent, "BackdropTemplate")
    -- MEDIUM + raised level: Blizzard's chat leftovers (GeneralDockManager etc.)
    -- live on LOW with high frame levels and were eating all clicks on our
    -- tabs/rail while our window sat below them.
    win:SetFrameStrata("MEDIUM")
    win:SetFrameLevel(20)
    local saved = self.db.win
    if saved and saved.point then
        win:SetSize(saved.w or 460, saved.h or 280)
        win:SetPoint(saved.point, UIParent, saved.point, saved.x or 30, saved.y or 30)
    else
        win:SetSize(460, 280)
        win:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 30, 40)
    end
    win:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    win:SetBackdropColor(0.035, 0.038, 0.045, alpha)
    win:SetBackdropBorderColor(0, 0, 0, 0.9)
    win:SetMovable(true)
    win:SetResizable(true)
    if win.SetResizeBounds then win:SetResizeBounds(300, 160, 900, 600) end
    win:SetClampedToScreen(true)
    self.win = win

    -- Drop shadow
    local shadow = win:CreateTexture(nil, "BACKGROUND", nil, -8)
    shadow:SetPoint("TOPLEFT", -7, 7)
    shadow:SetPoint("BOTTOMRIGHT", 7, -7)
    shadow:SetTexture(JugoUI.Media.textures.hqShadow or JugoUI.Media.textures.glow)
    shadow:SetVertexColor(0, 0, 0, 0.55)

    -- Glossy gradient body
    local grad = win:CreateTexture(nil, "BACKGROUND", nil, 1)
    grad:SetPoint("TOPLEFT", 1, -1); grad:SetPoint("BOTTOMRIGHT", -1, 1)
    grad:SetTexture(WHITE)
    JugoUI.Util.SetGradient(grad, "VERTICAL", 0.085, 0.090, 0.10, alpha, 0.028, 0.030, 0.038, alpha)
    self.winGrad = grad

    -- Signature accent line on top
    local accent = win:CreateTexture(nil, "ARTWORK", nil, 2)
    accent:SetPoint("TOPLEFT", 1, -1); accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(2)
    accent:SetTexture(WHITE)
    JugoUI.Util.SetGradient(accent, "HORIZONTAL", tr, tg, tb, 1, tr, tg, tb, 0.10)

    -- Header strip (tab row background) + hairline
    local header = win:CreateTexture(nil, "BACKGROUND", nil, 2)
    header:SetPoint("TOPLEFT", 1, -3); header:SetPoint("TOPRIGHT", -1, -3)
    header:SetHeight(HEADER_H)
    header:SetTexture(WHITE)
    JugoUI.Util.SetGradient(header, "VERTICAL", 0.10, 0.105, 0.12, alpha, 0.055, 0.058, 0.068, alpha)
    local headerLine = win:CreateTexture(nil, "ARTWORK", nil, 1)
    headerLine:SetPoint("TOPLEFT", 1, -(HEADER_H + 3))
    headerLine:SetPoint("TOPRIGHT", -1, -(HEADER_H + 3))
    headerLine:SetHeight(1)
    headerLine:SetColorTexture(1, 1, 1, 0.07)

    -- Header doubles as the drag handle
    local dragZone = CreateFrame("Frame", nil, win)
    dragZone:SetPoint("TOPLEFT", 0, 0)
    dragZone:SetPoint("TOPRIGHT", -30, 0)
    dragZone:SetHeight(HEADER_H + 3)
    dragZone:EnableMouse(true)
    dragZone:RegisterForDrag("LeftButton")
    dragZone:SetScript("OnDragStart", function() win:StartMoving() end)
    dragZone:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
        local point, _, _, x, y = win:GetPoint()
        ChatMod.db.win = { point = point, x = x, y = y, w = win:GetWidth(), h = win:GetHeight() }
    end)

    -- Resize grip (bottom-right)
    local grip = CreateFrame("Button", nil, win)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    local gripTex = grip:CreateTexture(nil, "OVERLAY")
    gripTex:SetAllPoints()
    gripTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetScript("OnMouseDown", function() win:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        win:StopMovingOrSizing()
        local point, _, _, x, y = win:GetPoint()
        ChatMod.db.win = { point = point, x = x, y = y, w = win:GetWidth(), h = win:GetHeight() }
        ChatMod:LayoutMessageFrames()
    end)

    -- Corner glow + watermark (art)
    local corner = win:CreateTexture(nil, "BACKGROUND", nil, 3)
    corner:SetSize(140, 70)
    corner:SetPoint("TOPLEFT", 1, -1)
    corner:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow)
    corner:SetVertexColor(tr, tg, tb, 0.10)
    corner:SetBlendMode("ADD")

    local wm = win:CreateTexture(nil, "BACKGROUND", nil, 3)
    wm:SetSize(56, 56)
    wm:SetPoint("BOTTOMRIGHT", -10, FOOTER_H + 6)
    wm:SetTexture(JugoUI.Media.textures.hqLogo or "Interface\\AddOns\\JugoUI\\Textures\\HQ_Logo")
    wm:SetAlpha(0.06)
    wm:SetDesaturated(true)
    wm:SetShown(self.db.watermark ~= false)
    self.watermark = wm

    self:BuildRail()
    self:BuildEditBox()
end

-- ============================================================
-- Left icon rail (all-new flat glyph buttons)
-- ============================================================
local function SetGlyph(tex, def)
    if def.atlas then
        local ok = pcall(tex.SetAtlas, tex, def.atlas)
        if ok then return end
    end
    tex:SetTexture(def.tex or "Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
end

local ICONS = {
    { atlas = "communities-icon-notification", tex = "Interface\\ICONS\\INV_Misc_Bell_01",
      tip = "Freunde & Whispers", badge = true,
      onClick = function() ToggleFriendsFrame(1) end },
    { atlas = "voicechat-icon-speaker", tex = "Interface\\Common\\VoiceChat-Speaker",
      tip = "Sound an/aus",
      onClick = function()
          local on = GetCVar and GetCVar("Sound_EnableAllSound") == "1"
          if SetCVar then pcall(SetCVar, "Sound_EnableAllSound", on and "0" or "1") end
          print("|cff00ff00JugoUI:|r Sound " .. (on and "aus" or "an"))
      end },
    { atlas = "voicechat-icon-textchat", tex = "Interface\\GossipFrame\\ChatBubbleGossipIcon",
      tip = "Kanäle",
      onClick = function() if ToggleChannelFrame then ToggleChannelFrame() end end },
    { atlas = "common-search-magnifyingglass", tex = "Interface\\Common\\UI-Searchbox-Icon",
      tip = "Suchen / Kopieren",
      onClick = function() ChatMod:ToggleCopy() end },
    { tex = "Interface\\Buttons\\UI-GuildButton-PublicNote-Up",
      tip = "Chat kopieren",
      onClick = function() ChatMod:ToggleCopy() end },
    { atlas = "QuestLog-icon-setting", tex = "Interface\\WorldMap\\Gear_64Grey",
      tip = "JugoUI Einstellungen",
      onClick = function() if JugoUI.Config and JugoUI.Config.Toggle then JugoUI.Config:Toggle() end end },
}

function ChatMod:BuildRail()
    local win = self.win
    local tr, tg, tb = ThemeColor()
    local alpha = self.db.bgAlpha or 0.9

    local col = CreateFrame("Frame", nil, win)
    col:SetPoint("TOPLEFT", 1, -(HEADER_H + 4))
    col:SetPoint("BOTTOMLEFT", 1, 1)
    col:SetWidth(RAIL_W)
    col:SetFrameLevel(win:GetFrameLevel() + 10)
    local railBg = col:CreateTexture(nil, "BACKGROUND", nil, 4)
    railBg:SetAllPoints()
    railBg:SetTexture(WHITE)
    JugoUI.Util.SetGradient(railBg, "VERTICAL", 0.05, 0.052, 0.062, alpha, 0.022, 0.024, 0.030, alpha)
    local div = col:CreateTexture(nil, "ARTWORK")
    div:SetWidth(1)
    div:SetPoint("TOPRIGHT", 0, -2)
    div:SetPoint("BOTTOMRIGHT", 0, 2)
    div:SetColorTexture(1, 1, 1, 0.06)

    local y = -6
    for _, def in ipairs(ICONS) do
        local btn = CreateFrame("Button", nil, col)
        btn:SetSize(26, 26)
        btn:SetPoint("TOP", 0, y)

        local halo = btn:CreateTexture(nil, "BACKGROUND")
        halo:SetPoint("CENTER")
        halo:SetSize(32, 32)
        halo:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow)
        halo:SetVertexColor(tr, tg, tb, 0)
        halo:SetBlendMode("ADD")
        btn.halo = halo

        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("CENTER")
        icon:SetSize(16, 16)
        SetGlyph(icon, def)
        icon:SetDesaturated(true)
        icon:SetVertexColor(0.62, 0.64, 0.70)
        btn.icon = icon

        if def.badge then
            local badge = btn:CreateFontString(nil, "OVERLAY")
            badge:SetFont(Font(), 9, "OUTLINE")
            badge:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 3, -1)
            badge:SetTextColor(tr, tg, tb)
            self.socialBadge = badge
        end

        btn:SetScript("OnEnter", function(s)
            s.halo:SetVertexColor(tr, tg, tb, 0.35)
            s.icon:SetDesaturated(false)
            s.icon:SetVertexColor(tr, tg, tb)
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            GameTooltip:AddLine(def.tip, 1, 1, 1)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(s)
            s.halo:SetVertexColor(tr, tg, tb, 0)
            s.icon:SetDesaturated(true)
            s.icon:SetVertexColor(0.62, 0.64, 0.70)
            GameTooltip:Hide()
        end)
        btn:SetScript("OnClick", def.onClick)
        y = y - 30
    end

    self:UpdateSocialBadge()
    if not self._badgeFrame then
        local bf = CreateFrame("Frame")
        bf:RegisterEvent("FRIENDLIST_UPDATE")
        bf:RegisterEvent("BN_FRIEND_INFO_CHANGED")
        bf:SetScript("OnEvent", function() ChatMod:UpdateSocialBadge() end)
        self._badgeFrame = bf
    end
end

function ChatMod:UpdateSocialBadge()
    if not self.socialBadge then return end
    local online = (C_FriendList and C_FriendList.GetNumOnlineFriends and C_FriendList.GetNumOnlineFriends()) or 0
    if BNGetNumFriends then
        local _, numOnline = BNGetNumFriends()
        online = online + (numOnline or 0)
    end
    self.socialBadge:SetText(online > 0 and online or "")
end

-- ============================================================
-- Message display: one ScrollingMessageFrame per WoW chat window,
-- fed live by mirroring the hidden ChatFrames' AddMessage.
-- ============================================================
ChatMod.smf = {}

function ChatMod:GetSMF(i)
    if self.smf[i] then return self.smf[i] end
    local win = self.win
    local s = CreateFrame("ScrollingMessageFrame", nil, win)
    s:SetPoint("TOPLEFT", RAIL_W + 8, -(HEADER_H + 8))
    s:SetPoint("BOTTOMRIGHT", -8, FOOTER_H + 4)
    s:SetFont(Font(), self.db.fontSize or 13, "")
    s:SetShadowOffset(1, -1)
    s:SetShadowColor(0, 0, 0, 0.9)
    s:SetJustifyH("LEFT")
    s:SetFading(false)
    s:SetMaxLines(500)
    if s.SetSpacing then s:SetSpacing(self.db.messageSpacing or 4) end
    s:SetFrameLevel(self.win:GetFrameLevel() + 5)
    s:SetHyperlinksEnabled(true)
    s:EnableMouse(true)
    s:SetScript("OnHyperlinkClick", function(_, link, text, button)
        SetItemRef(link, text, button, _G["ChatFrame" .. i] or ChatFrame1)
    end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self2, delta)
        if delta > 0 then
            if IsShiftKeyDown() then self2:ScrollToTop()
            elseif IsControlKeyDown() then for _ = 1, 10 do self2:ScrollUp() end
            else for _ = 1, 3 do self2:ScrollUp() end end
        else
            if IsShiftKeyDown() then self2:ScrollToBottom()
            elseif IsControlKeyDown() then for _ = 1, 10 do self2:ScrollDown() end
            else for _ = 1, 3 do self2:ScrollDown() end end
        end
    end)
    s:Hide()
    self.smf[i] = s

    -- Mirror the hidden WoW chat frame into our display
    local cf = _G["ChatFrame" .. i]
    if cf and not cf._jugoMirror then
        cf._jugoMirror = true
        -- Backfill existing history
        if cf.GetNumMessages then
            local total = cf:GetNumMessages()
            for m = math.max(1, total - 200), total do
                local msg, r, g, b = cf:GetMessageInfo(m)
                if msg then s:AddMessage(msg, r or 1, g or 1, b or 1) end
            end
        end
        hooksecurefunc(cf, "AddMessage", function(_, msg, r, g, b)
            local smf = ChatMod.smf[i]
            if smf and msg then smf:AddMessage(msg, r or 1, g or 1, b or 1) end
        end)
    end
    return s
end

function ChatMod:LayoutMessageFrames()
    for _, s in pairs(self.smf) do
        s:SetPoint("TOPLEFT", RAIL_W + 8, -(HEADER_H + 8))
        s:SetPoint("BOTTOMRIGHT", -8, FOOTER_H + 4)
    end
end

-- ============================================================
-- Custom tab row (our own buttons; Blizzard tabs stay hidden)
-- ============================================================
ChatMod.tabs = {}

function ChatMod:BuildTabs()
    local win = self.win
    if not win then return end
    local tr, tg, tb = ThemeColor()

    for _, t in ipairs(self.tabs) do t:Hide() end

    local x = RAIL_W + 8
    local n = 0
    for i = 1, NUM do
        local name = GetChatWindowInfo(i)
        local cf = _G["ChatFrame" .. i]
        local _, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(i)
        local exists = name and name ~= "" and cf and (docked or shown or i <= 2 or cf.isDocked)
        if exists then
            n = n + 1
            local tab = self.tabs[n]
            if not tab then
                tab = CreateFrame("Button", nil, win)
                tab:SetHeight(HEADER_H)
                tab:SetFrameLevel(win:GetFrameLevel() + 10)
                local fs = tab:CreateFontString(nil, "OVERLAY")
                fs:SetPoint("CENTER", 0, 0)
                tab.text = fs
                local pill = tab:CreateTexture(nil, "BACKGROUND")
                pill:SetPoint("TOPLEFT", 2, -4)
                pill:SetPoint("BOTTOMRIGHT", -2, 4)
                pill:SetTexture(WHITE)
                tab.pill = pill
                local ul = tab:CreateTexture(nil, "OVERLAY")
                ul:SetHeight(2)
                ul:SetPoint("BOTTOMLEFT", 4, 1)
                ul:SetPoint("BOTTOMRIGHT", -4, 1)
                ul:SetTexture(WHITE)
                tab.underline = ul
                self.tabs[n] = tab
            end
            tab.chatIndex = i
            tab.text:SetFont(Font(), 12, "")
            tab.text:SetText(name)
            tab:SetWidth(tab.text:GetStringWidth() + 22)
            tab:ClearAllPoints()
            tab:SetPoint("TOPLEFT", x, -3)
            tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            tab:SetScript("OnClick", function(_, btn)
                ChatMod:SelectTab(i)
                if btn == "RightButton" then
                    -- Open Blizzard's tab context menu (rename / font size /
                    -- background / filters / settings) on the hidden real tab.
                    local blizzTab = _G["ChatFrame" .. i .. "Tab"]
                    if blizzTab and FCF_Tab_OnClick then
                        pcall(FCF_Tab_OnClick, blizzTab, "RightButton")
                    end
                end
            end)
            tab:SetScript("OnEnter", function(t2) if ChatMod.selected ~= t2.chatIndex then t2.text:SetTextColor(ThemeColor()) end end)
            tab:SetScript("OnLeave", function() ChatMod:PaintTabs() end)
            tab:Show()
            x = x + tab:GetWidth() + 2
        end
    end

    -- "+" button after the last tab
    if not self.plusBtn then
        local plus = CreateFrame("Button", nil, win)
        plus:SetSize(22, HEADER_H)
        plus:SetFrameLevel(win:GetFrameLevel() + 10)
        local pt = plus:CreateFontString(nil, "OVERLAY")
        pt:SetFont(Font(), 16, "OUTLINE")
        pt:SetPoint("CENTER", 0, 0)
        pt:SetText("+")
        plus.text = pt
        plus:SetScript("OnEnter", function() pt:SetTextColor(ThemeColor()) end)
        plus:SetScript("OnLeave", function() pt:SetTextColor(0.55, 0.56, 0.62) end)
        plus:SetScript("OnClick", function()
            if FCF_OpenNewWindow then FCF_OpenNewWindow() end
        end)
        pt:SetTextColor(0.55, 0.56, 0.62)
        self.plusBtn = plus
    end
    self.plusBtn:ClearAllPoints()
    self.plusBtn:SetPoint("TOPLEFT", x, -3)
    self.plusBtn:Show()

    self:PaintTabs()
end

function ChatMod:PaintTabs()
    local tr, tg, tb = ThemeColor()
    for _, tab in ipairs(self.tabs) do
        if tab:IsShown() then
            if tab.chatIndex == self.selected then
                tab.text:SetTextColor(1, 1, 1)
                tab.pill:SetVertexColor(tr, tg, tb, 0.12)
                tab.underline:SetVertexColor(tr, tg, tb, 1)
                tab.underline:Show()
            else
                tab.text:SetTextColor(0.55, 0.56, 0.62)
                tab.pill:SetVertexColor(1, 1, 1, 0)
                tab.underline:Hide()
            end
        end
    end
end

function ChatMod:SelectTab(i)
    self.selected = i
    for idx, s in pairs(self.smf) do s:SetShown(idx == i) end
    local s = self:GetSMF(i)
    s:Show()
    s:ScrollToBottom()
    self:PaintTabs()
end

-- ============================================================
-- Edit box docked into the footer
-- ============================================================
function ChatMod:AnchorEditBox()
    local win = self.win
    local editBox = ChatFrame1EditBox
    if not (win and editBox) then return end
    editBox:ClearAllPoints()
    editBox:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", RAIL_W + 4, 4)
    editBox:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -4, 4)
    editBox:SetHeight(FOOTER_H - 8)
    -- Must sit ABOVE the MEDIUM-strata window or it lands behind the backdrop
    pcall(editBox.SetFrameStrata, editBox, "MEDIUM")
    pcall(editBox.SetFrameLevel, editBox, win:GetFrameLevel() + 30)
end

function ChatMod:BuildEditBox()
    local win = self.win
    local editBox = ChatFrame1EditBox
    if not editBox then return end
    local tr, tg, tb = ThemeColor()

    editBox:SetAltArrowKeyMode(false)
    self:AnchorEditBox()
    editBox:SetFont(Font(), (self.db.fontSize or 13) + 1, "")
    -- Blizzard re-anchors the edit box when chat is activated; snap it back.
    if not self._editHooked then
        self._editHooked = true
        hooksecurefunc("ChatEdit_ActivateChat", function(eb)
            if eb == ChatFrame1EditBox then ChatMod:AnchorEditBox() end
        end)
        hooksecurefunc("ChatEdit_DeactivateChat", function(eb)
            if eb == ChatFrame1EditBox then ChatMod:AnchorEditBox() end
        end)
    end

    for _, t in pairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
        local tex = _G["ChatFrame1EditBox" .. t]
        if tex then tex:SetTexture(nil) end
    end

    if not editBox.JugoBG then
        local bg = CreateFrame("Frame", nil, editBox, "BackdropTemplate")
        bg:SetPoint("TOPLEFT", -2, 2)
        bg:SetPoint("BOTTOMRIGHT", 2, -2)
        bg:SetFrameLevel(math.max(0, editBox:GetFrameLevel() - 1))
        bg:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        bg:SetBackdropColor(0.05, 0.052, 0.062, 0.95)
        bg:SetBackdropBorderColor(tr, tg, tb, 0.35)

        local accent = bg:CreateTexture(nil, "OVERLAY")
        accent:SetPoint("TOPLEFT", 1, -1)
        accent:SetPoint("BOTTOMLEFT", 1, 1)
        accent:SetWidth(2)
        accent:SetColorTexture(tr, tg, tb, 0.9)
        editBox:HookScript("OnEditFocusGained", function() bg:SetBackdropBorderColor(tr, tg, tb, 0.9) end)
        editBox:HookScript("OnEditFocusLost", function() bg:SetBackdropBorderColor(tr, tg, tb, 0.35) end)
        editBox.JugoBG = bg
    end
end

-- ============================================================
-- Copy window
-- ============================================================
function ChatMod:ToggleCopy()
    local f = self.copyFrame
    if f and f:IsShown() then f:Hide(); return end
    if not f then
        f = CreateFrame("Frame", "JugoUI_ChatCopy", UIParent, "BackdropTemplate")
        f:SetSize(560, 360)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true); f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        f:SetBackdropColor(0.04, 0.043, 0.05, 0.98)
        f:SetBackdropBorderColor(ThemeColor())

        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)

        local scroll = CreateFrame("ScrollFrame", "JugoUI_ChatCopyScroll", f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 10, -28)
        scroll:SetPoint("BOTTOMRIGHT", -30, 10)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(510)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function() f:Hide() end)
        scroll:SetScrollChild(edit)
        f.edit = edit
        self.copyFrame = f
    end

    local cf = _G["ChatFrame" .. (self.selected or 1)] or ChatFrame1
    local lines = {}
    if cf and cf.GetNumMessages then
        for i = 1, cf:GetNumMessages() do
            local msg = cf:GetMessageInfo(i)
            if msg then
                msg = msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                       :gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", "")
                lines[#lines + 1] = msg
            end
        end
    end
    f.edit:SetText(table.concat(lines, "\n"))
    f:Show()
    f.edit:HighlightText()
    f.edit:SetFocus()
end

-- ============================================================
-- Functional helpers
-- ============================================================
function ChatMod:SetupClassColors()
    if SetCVar then pcall(function() SetCVar("chatClassColorOverride", "0") end) end
end

function ChatMod:SetupTimestamps()
    if self.db and self.db.timestamps == false then
        CHAT_TIMESTAMP_FORMAT = nil
        if SetCVar then pcall(function() SetCVar("showTimestamps", "none") end) end
        return
    end
    if SetCVar then pcall(function() SetCVar("showTimestamps", "%H:%M") end) end
    CHAT_TIMESTAMP_FORMAT = "|cff787b85%H:%M|r |cff45474f||r "
end

-- ============================================================
-- Compatibility surface
-- ============================================================
function ChatMod:GetFont() return Font() end
function ChatMod:HideBlizzardButtons() self:HideBlizzardChat() end
function ChatMod:UpdateButtonVisibility() end
function ChatMod:StyleAllTabs() self:BuildTabs() end

function ChatMod:ApplySettings()
    self.db = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.chat or self.db
    if not self.db then return end
    self:SetupTimestamps()
    for _, s in pairs(self.smf) do
        s:SetFont(Font(), self.db.fontSize or 13, "")
        if s.SetSpacing then s:SetSpacing(self.db.messageSpacing or 4) end
    end
    if self.win then
        self.win:SetBackdropColor(0.035, 0.038, 0.045, self.db.bgAlpha or 0.9)
        if self.winGrad then
            JugoUI.Util.SetGradient(self.winGrad, "VERTICAL",
                0.085, 0.090, 0.10, self.db.bgAlpha or 0.9,
                0.028, 0.030, 0.038, self.db.bgAlpha or 0.9)
        end
    end
    if self.watermark then
        self.watermark:SetShown(self.db.watermark ~= false)
    end
    self:PaintTabs()
end

-- ============================================================
-- Register + initialize
-- ============================================================
local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("Chat", ChatMod)
    end
end

local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        RegisterModule()
        ChatMod:Initialize()
    end)
end)
