-- JugoUI Chat
-- A fully custom chat window. It is NOT Blizzard's chat window any more:
--   * an own movable / resizable panel with its own message display
--     (ScrollingMessageFrames that mirror WoW's hidden chat engine)
--   * an own tab row, built from the WoW chat windows and rendered by us
--   * an own icon rail (friends / sound / channels / search + copy / settings)
--   * the edit box docked into the panel footer
-- WoW's ChatFrames keep running INVISIBLY underneath as the message engine
-- (routing, channels, history), so chat itself can never break. When the module
-- is switched off everything that was taken over is handed back.
--
-- Timestamps and URL links are added to OUR display only. Blizzard's chat
-- strings (CHAT_TIMESTAMP_FORMAT & co.) are never written: a tainted chat event
-- handler would choke on the secret message strings of 12.x.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local Chat = JugoUI.Core:CreateModule("Chat", true)
JugoUI.Chat = Chat

Chat.defaults = {
    enabled        = true,
    fontSize       = 12,
    bgAlpha        = 0.85,
    messageSpacing = 4,
    classColors    = true,
    timestamps     = true,
    urlLinks       = true,
    watermark      = false,
    copyChat       = true,
}

local WHITE = "Interface\\Buttons\\WHITE8X8"
local NUM = _G.NUM_CHAT_WINDOWS or 10
local RAIL_W, HEADER_H, FOOTER_H = 30, 26, 30
local MAX_LINES, BACKFILL = 500, 200
local TAB_DIM = { 0.55, 0.56, 0.62 }
local GLYPH_DIM = { 0.62, 0.64, 0.70 }

-- runtime state (module-level so the Config / other modules can look at it)
Chat.smf = {}            -- chat index -> ScrollingMessageFrame
Chat.tabs = {}           -- pooled tab buttons
Chat.railButtons = {}    -- id -> rail button
Chat.bg = {}             -- alpha-dependent gradients, repainted on bgAlpha change
Chat.saved = {}          -- Blizzard frame -> original state
Chat.mirrored = {}       -- chat index -> AddMessage hook installed

-- ---- small helpers ------------------------------------------------------------------
local function Theme() return Util.GetThemeColor() end

local function Font()
    local media = JugoUI.Media
    return (media and media.fonts and media.fonts.normal) or "Fonts/ARIALN.TTF"
end

local function MediaTex(name)
    local t = JugoUI.Media and JugoUI.Media.textures
    return t and t[name]
end

-- A colour channel from a chat message: secret values are passed through untouched.
local function Chan(v)
    if Util.IsSecret(v) then return v end
    return v or 1
end

-- hooksecurefunc only for functions that exist on this client.
local function Hook(owner, name, fn)
    if type(owner) == "table" and type(owner[name]) == "function" then
        hooksecurefunc(owner, name, fn)
        return true
    end
    return false
end

-- Name and state of a WoW chat window.
local function WindowInfo(i)
    if not GetChatWindowInfo then
        return i == 1 and (_G.GENERAL or "General") or nil
    end
    local name, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(i)
    return name, shown, docked
end

-- ---- text processing (our display only) -------------------------------------------------
local URL_CHARS = "[%w%-%._~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+"
local P_HTTP = "https?://" .. URL_CHARS
local P_WWW = "%f[%w]www%." .. URL_CHARS

local function WrapURL(url)
    local tail = url:match("[%.,;:!%?%)%]']+$") or ""
    local core = url:sub(1, #url - #tail)
    return ("%s|Hjugourl:%s|h%s|h|r%s"):format(Util.GetThemeColorCode(), core, core, tail)
end

-- Turn http(s):// and www. URLs into clickable links. One left-to-right scan, so
-- a URL never gets wrapped twice.
local function Linkify(msg)
    if not (msg:find("http", 1, true) or msg:find("www.", 1, true)) then return msg end
    local out, pos = {}, 1
    while true do
        local s1, e1 = msg:find(P_HTTP, pos)
        local s2, e2 = msg:find(P_WWW, pos)
        local s, e
        if s1 and (not s2 or s1 <= s2) then s, e = s1, e1 else s, e = s2, e2 end
        if not s then break end
        out[#out + 1] = msg:sub(pos, s - 1)
        out[#out + 1] = WrapURL(msg:sub(s, e))
        pos = e + 1
    end
    out[#out + 1] = msg:sub(pos)
    return table.concat(out)
end

local function BlizzardStamps()
    local v = GetCVar and GetCVar("showTimestamps")
    return v ~= nil and v ~= "none"
end

local function Stamp()
    return ("|cff787b85%s|r |cff45474f||r "):format(date("%H:%M"))
end

-- Plain text of a chat line (copy window).
local function Strip(msg)
    msg = msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
             :gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    return (msg:gsub("||", "|"))
end

-- `live` messages get a timestamp; backfilled history has no known time.
function Chat:Process(msg, live)
    if type(msg) ~= "string" or Util.IsSecret(msg) then return msg end
    if self:GetSetting("urlLinks") ~= false then msg = Linkify(msg) end
    if live and self:GetSetting("timestamps") ~= false and not BlizzardStamps() then
        msg = Stamp() .. msg
    end
    return msg
end

-- ---- Blizzard chat: keep it RUNNING but fully invisible ------------------------------------
-- A one-shot SetAlpha(0) is not enough: Blizzard's fading (mouse-over, whisper
-- flash, dock updates) keeps restoring the alpha. The hook re-zeroes it while we
-- are active; once we are off it does nothing.
local alphaPinned = setmetatable({}, { __mode = "k" })

local function PinAlpha(frame)
    if alphaPinned[frame] then return end
    alphaPinned[frame] = true
    hooksecurefunc(frame, "SetAlpha", function(f, a)
        if Chat.active and a and a > 0 then f:SetAlpha(0) end
    end)
end

function Chat:Detach(frame, full)
    if not frame then return end
    if not self.saved[frame] then
        local s = { mouse = frame:IsMouseEnabled() }
        if full then
            s.wheel = frame:IsMouseWheelEnabled()
            s.clamped = frame:IsClampedToScreen()
        end
        self.saved[frame] = s
    end
    PinAlpha(frame)
    frame:SetAlpha(0)
    frame:EnableMouse(false)
    if full then
        frame:EnableMouseWheel(false)
        frame:SetClampedToScreen(false)
    end
end

local EXTRA_FRAMES = { "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton", "GeneralDockManager" }

function Chat:HideBlizzardChat()
    if not self.active then return end
    for i = 1, NUM do
        self:Detach(_G["ChatFrame" .. i], true)
        self:Detach(_G["ChatFrame" .. i .. "Tab"])
        self:Detach(_G["ChatFrame" .. i .. "ButtonFrame"])
    end
    for _, name in ipairs(EXTRA_FRAMES) do self:Detach(_G[name]) end
end

function Chat:ReleaseBlizzardChat()
    for frame, s in pairs(self.saved) do
        frame:SetAlpha(1)
        frame:EnableMouse(s.mouse)
        if s.wheel ~= nil then
            frame:EnableMouseWheel(s.wheel)
            frame:SetClampedToScreen(s.clamped)
        end
    end
    wipe(self.saved)
end

-- ---- edit box --------------------------------------------------------------------------------
local EDIT_TEXTURES = { "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }

function Chat:EditBox() return _G.ChatFrame1EditBox end

local function EditTextures(eb)
    local list, seen = {}, {}
    for _, name in ipairs(EDIT_TEXTURES) do
        local tex = _G["ChatFrame1EditBox" .. name] or eb[name] or eb[name:sub(1, 1):lower() .. name:sub(2)]
        if type(tex) == "table" and tex.SetAlpha and not seen[tex] then
            seen[tex] = true
            list[#list + 1] = tex
        end
    end
    return list
end

function Chat:AnchorEditBox()
    local eb, win = self:EditBox(), self.win
    if not (self.active and win and eb) then return end
    eb:ClearAllPoints()
    eb:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", RAIL_W + 4, 4)
    eb:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -4, 4)
    eb:SetHeight(FOOTER_H - 8)
    -- Must sit ABOVE the MEDIUM-strata window or it lands behind the backdrop.
    eb:SetFrameStrata("MEDIUM")
    eb:SetFrameLevel(win:GetFrameLevel() + 30)
end

function Chat:SkinEditBox()
    local eb = self:EditBox()
    if not eb then return end

    if not self.editSaved then
        local points = {}
        for i = 1, eb:GetNumPoints() do points[i] = { eb:GetPoint(i) } end
        local font, size, flags = eb:GetFont()
        self.editSaved = {
            points = points, strata = eb:GetFrameStrata(), level = eb:GetFrameLevel(),
            height = eb:GetHeight(), font = font, size = size, flags = flags,
            altArrow = eb.GetAltArrowKeyMode and eb:GetAltArrowKeyMode(),
            ignoreAlpha = eb.IsIgnoringParentAlpha and eb:IsIgnoringParentAlpha() or false,
        }
    end

    -- The edit box may be a child of the (now invisible) ChatFrame1.
    if eb.SetIgnoreParentAlpha then eb:SetIgnoreParentAlpha(true) end
    if eb.SetAltArrowKeyMode then eb:SetAltArrowKeyMode(false) end
    for _, tex in ipairs(EditTextures(eb)) do tex:SetAlpha(0) end
    self:AnchorEditBox()

    if not eb.JugoBG then
        local bg = CreateFrame("Frame", nil, eb, "BackdropTemplate")
        bg:SetPoint("TOPLEFT", -2, 2)
        bg:SetPoint("BOTTOMRIGHT", 2, -2)
        bg:SetFrameLevel(math.max(0, eb:GetFrameLevel() - 1))
        bg:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
        bg:SetBackdropColor(0.07, 0.074, 0.086, 0.95)
        local accent = bg:CreateTexture(nil, "OVERLAY")
        accent:SetPoint("TOPLEFT", 1, -1)
        accent:SetPoint("BOTTOMLEFT", 1, 1)
        accent:SetWidth(2)
        bg.accent = accent
        eb.JugoBG = bg
    end
    eb.JugoBG:Show()
    self:PaintEditBox()

    if not self.editHooked then
        self.editHooked = true
        eb:HookScript("OnEditFocusGained", function() Chat:PaintEditBox(true) end)
        eb:HookScript("OnEditFocusLost", function() Chat:PaintEditBox(false) end)
        eb:HookScript("OnShow", function() Chat:AnchorEditBox() end)
    end
end

function Chat:PaintEditBox(focused)
    local eb = self:EditBox()
    local bg = eb and eb.JugoBG
    if not bg then return end
    if focused == nil then focused = eb:HasFocus() end
    local r, g, b = Theme()
    if focused then bg:SetBackdropBorderColor(r, g, b, 0.75) else bg:SetBackdropBorderColor(unpack(JugoUI.Surface.border)) end
    bg.accent:SetColorTexture(r, g, b, 0.9)
end

function Chat:RestoreEditBox()
    local eb, s = self:EditBox(), self.editSaved
    if not (eb and s) then return end
    if eb.JugoBG then eb.JugoBG:Hide() end
    for _, tex in ipairs(EditTextures(eb)) do tex:SetAlpha(1) end
    eb:ClearAllPoints()
    for _, p in ipairs(s.points) do eb:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
    eb:SetFrameStrata(s.strata)
    eb:SetFrameLevel(s.level)
    eb:SetHeight(s.height)
    if s.font then eb:SetFont(s.font, s.size, s.flags) end
    if eb.SetAltArrowKeyMode and s.altArrow ~= nil then eb:SetAltArrowKeyMode(s.altArrow) end
    if eb.SetIgnoreParentAlpha then eb:SetIgnoreParentAlpha(s.ignoreAlpha) end
end

-- ---- the window ---------------------------------------------------------------------------------
function Chat:PlaceWindow()
    local win, saved = self.win, self:GetSetting("win")
    win:ClearAllPoints()
    if type(saved) == "table" and saved.point then
        win:SetSize(saved.w or 460, saved.h or 280)
        win:SetPoint(saved.point, UIParent, saved.relPoint or saved.point, saved.x or 30, saved.y or 30)
    else
        win:SetSize(460, 280)
        win:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 30, 40)
    end
end

function Chat:SaveWindow()
    local win = self.win
    local point, _, relPoint, x, y = win:GetPoint()
    x, y = JugoUI.Util.SnapOffset(x), JugoUI.Util.SnapOffset(y)
    self:SetSetting("win", { point = point, relPoint = relPoint, x = x, y = y, w = win:GetWidth(), h = win:GetHeight() })
end

function Chat:BuildWindow()
    if self.win then return self.win end
    local tr, tg, tb = Theme()

    local win = CreateFrame("Frame", "JugoUI_ChatWindow", UIParent, "BackdropTemplate")
    -- MEDIUM + raised level: Blizzard's chat leftovers (GeneralDockManager etc.) live
    -- on LOW with high frame levels and would eat the clicks on our tabs / rail.
    win:SetFrameStrata("MEDIUM")
    win:SetFrameLevel(20)
    win:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    win:SetBackdropBorderColor(1, 1, 1, 0.08)
    win:SetMovable(true)
    win:SetResizable(true)
    if win.SetResizeBounds then
        win:SetResizeBounds(300, 160, 900, 600)
    elseif win.SetMinResize then
        win:SetMinResize(300, 160)
        win:SetMaxResize(900, 600)
    end
    win:SetClampedToScreen(true)
    self.win = win
    self:PlaceWindow()

    -- drop shadow
    local shadow = win:CreateTexture(nil, "BACKGROUND", nil, -8)
    shadow:SetPoint("TOPLEFT", -7, 7)
    shadow:SetPoint("BOTTOMRIGHT", 7, -7)
    shadow:SetTexture(MediaTex("hqShadow") or MediaTex("glow"))
    shadow:SetVertexColor(0, 0, 0, 0)   -- flat style: no drop shadow

    -- flat body
    local body = win:CreateTexture(nil, "BACKGROUND", nil, 1)
    body:SetPoint("TOPLEFT", 1, -1)
    body:SetPoint("BOTTOMRIGHT", -1, 1)
    body:SetTexture(WHITE)
    self.bg[#self.bg + 1] = { body, "VERTICAL", 0.058, 0.062, 0.072, 0.058, 0.062, 0.072 }

    -- signature accent line on top
    local accent = win:CreateTexture(nil, "ARTWORK", nil, 2)
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(JugoUI.Px(1))
    accent:SetTexture(WHITE)
    self.accent = accent

    -- header strip (tab row background) + hairline
    local header = win:CreateTexture(nil, "BACKGROUND", nil, 2)
    header:SetPoint("TOPLEFT", 1, -3)
    header:SetPoint("TOPRIGHT", -1, -3)
    header:SetHeight(HEADER_H)
    header:SetTexture(WHITE)
    self.bg[#self.bg + 1] = { header, "VERTICAL", 0.082, 0.087, 0.098, 0.082, 0.087, 0.098 }
    local line = win:CreateTexture(nil, "ARTWORK", nil, 1)
    line:SetPoint("TOPLEFT", 1, -(HEADER_H + 3))
    line:SetPoint("TOPRIGHT", -1, -(HEADER_H + 3))
    line:SetHeight(JugoUI.Px(1))
    line:SetColorTexture(1, 1, 1, 0.07)

    -- the header doubles as the drag handle
    local drag = CreateFrame("Frame", nil, win)
    drag:SetPoint("TOPLEFT", 0, 0)
    drag:SetPoint("TOPRIGHT", -30, 0)
    drag:SetHeight(HEADER_H + 3)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() win:StartMoving() end)
    drag:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
        Chat:SaveWindow()
    end)

    -- resize grip (bottom right); the message frames follow the window anchors
    local grip = CreateFrame("Button", nil, win)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    local gripTex = grip:CreateTexture(nil, "OVERLAY")
    gripTex:SetAllPoints()
    gripTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetScript("OnMouseDown", function() win:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        win:StopMovingOrSizing()
        Chat:SaveWindow()
    end)

    -- corner glow + watermark
    local corner = win:CreateTexture(nil, "BACKGROUND", nil, 3)
    corner:SetSize(140, 70)
    corner:SetPoint("TOPLEFT", 1, -1)
    corner:SetTexture(MediaTex("hqGlow") or MediaTex("glow"))
    corner:SetBlendMode("ADD")
    self.corner = corner

    local wm = win:CreateTexture(nil, "BACKGROUND", nil, 3)
    wm:SetSize(56, 56)
    wm:SetPoint("BOTTOMRIGHT", -10, FOOTER_H + 6)
    wm:SetTexture(MediaTex("hqLogo") or "Interface\\AddOns\\JugoUI\\Textures\\HQ_Logo")
    wm:SetAlpha(0.06)
    wm:SetDesaturated(true)
    self.watermark = wm

    self:BuildRail()
    return win
end

-- ---- icon rail ------------------------------------------------------------------------------------
local function SetGlyph(tex, def)
    if def.atlas and pcall(tex.SetAtlas, tex, def.atlas) then return end
    tex:SetTexture(def.tex or "Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
end

local ICONS = {
    { id = "social", atlas = "communities-icon-notification", tex = "Interface\\ICONS\\INV_Misc_Bell_01",
      tip = "Freunde & Whispers", badge = true,
      onClick = function() if ToggleFriendsFrame then ToggleFriendsFrame(1) end end },
    { id = "sound", atlas = "voicechat-icon-speaker", tex = "Interface\\Common\\VoiceChat-Speaker",
      tip = "Sound an/aus",
      onClick = function()
          local on = GetCVar and GetCVar("Sound_EnableAllSound") == "1"
          if SetCVar then pcall(SetCVar, "Sound_EnableAllSound", on and "0" or "1") end
          Util.Print(on and "Sound aus" or "Sound an")
      end },
    { id = "channels", atlas = "voicechat-icon-textchat", tex = "Interface\\GossipFrame\\ChatBubbleGossipIcon",
      tip = "Kanäle",
      onClick = function() if ToggleChannelFrame then ToggleChannelFrame() end end },
    { id = "copy", atlas = "common-search-magnifyingglass", tex = "Interface\\Common\\UI-Searchbox-Icon",
      tip = "Suchen / Kopieren", setting = "copyChat",
      onClick = function() Chat:ToggleCopy() end },
    { id = "settings", atlas = "QuestLog-icon-setting", tex = "Interface\\WorldMap\\Gear_64Grey",
      tip = "JugoUI Einstellungen",
      onClick = function() if JugoUI.Config and JugoUI.Config.Toggle then JugoUI.Config:Toggle() end end },
}

function Chat:BuildRail()
    local win = self.win
    local col = CreateFrame("Frame", nil, win)
    col:SetPoint("TOPLEFT", 1, -(HEADER_H + 4))
    col:SetPoint("BOTTOMLEFT", 1, 1)
    col:SetWidth(RAIL_W)
    col:SetFrameLevel(win:GetFrameLevel() + 10)

    local railBg = col:CreateTexture(nil, "BACKGROUND", nil, 4)
    railBg:SetAllPoints()
    railBg:SetTexture(WHITE)
    self.bg[#self.bg + 1] = { railBg, "VERTICAL", 0.048, 0.051, 0.059, 0.048, 0.051, 0.059 }
    local div = col:CreateTexture(nil, "ARTWORK")
    div:SetWidth(JugoUI.Px(1))
    div:SetPoint("TOPRIGHT", 0, -2)
    div:SetPoint("BOTTOMRIGHT", 0, 2)
    div:SetColorTexture(1, 1, 1, 0.06)
    self.rail = col

    for _, def in ipairs(ICONS) do
        local btn = CreateFrame("Button", nil, col)
        btn:SetSize(26, 26)

        local halo = btn:CreateTexture(nil, "BACKGROUND")
        halo:SetPoint("CENTER")
        halo:SetSize(32, 32)
        halo:SetTexture(MediaTex("hqGlow") or MediaTex("glow"))
        halo:SetBlendMode("ADD")
        halo:SetVertexColor(0, 0, 0, 0)
        btn.halo = halo

        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("CENTER")
        icon:SetSize(16, 16)
        SetGlyph(icon, def)
        icon:SetDesaturated(true)
        icon:SetVertexColor(GLYPH_DIM[1], GLYPH_DIM[2], GLYPH_DIM[3])
        btn.icon = icon

        if def.badge then
            local badge = btn:CreateFontString(nil, "OVERLAY")
            badge:SetFont(Font(), 10, "OUTLINE")
            badge:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 3, -1)
            self.socialBadge = badge
        end

        btn:SetScript("OnEnter", function(s)
            local r, g, b = Theme()
            s.halo:SetVertexColor(r, g, b, 0.35)
            s.icon:SetDesaturated(false)
            s.icon:SetVertexColor(r, g, b)
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            GameTooltip:AddLine(JugoUI.T and JugoUI.T(def.tip) or def.tip, 1, 1, 1)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(s)
            local r, g, b = Theme()
            s.halo:SetVertexColor(r, g, b, 0)
            s.icon:SetDesaturated(true)
            s.icon:SetVertexColor(GLYPH_DIM[1], GLYPH_DIM[2], GLYPH_DIM[3])
            GameTooltip:Hide()
        end)
        btn:SetScript("OnClick", def.onClick)
        self.railButtons[def.id] = btn
    end
end

-- Stack the visible rail buttons ("copyChat" can hide the search / copy button).
function Chat:LayoutRail()
    local y = -6
    for _, def in ipairs(ICONS) do
        local btn = self.railButtons[def.id]
        if btn then
            local show = not def.setting or self:GetSetting(def.setting) ~= false
            btn:SetShown(show)
            if show then
                btn:ClearAllPoints()
                btn:SetPoint("TOP", self.rail, "TOP", 0, y)
                y = y - 30
            end
        end
    end
end

function Chat:UpdateSocialBadge()
    if not self.socialBadge then return end
    local online = (C_FriendList and C_FriendList.GetNumOnlineFriends and C_FriendList.GetNumOnlineFriends()) or 0
    if BNGetNumFriends then
        local _, numOnline = BNGetNumFriends()
        online = online + (numOnline or 0)
    end
    self.socialBadge:SetText(online > 0 and online or "")
end

-- ---- message display ------------------------------------------------------------------------------------
-- One ScrollingMessageFrame per WoW chat window, created when the tab is first
-- opened (the combat log would otherwise be mirrored for nothing), then fed live
-- by hooking the hidden ChatFrame's AddMessage.
local TIP_TYPES = { item = true, spell = true, enchant = true, quest = true, achievement = true, currency = true, talent = true }

function Chat:AddLine(smf, msg, r, g, b, live)
    local ok = pcall(smf.AddMessage, smf, self:Process(msg, live), Chan(r), Chan(g), Chan(b))
    return ok
end

-- (Re)fill an SMF from the history of the hidden WoW chat window.
function Chat:Backfill(i)
    local smf, cf = self.smf[i], _G["ChatFrame" .. i]
    if not (smf and cf and cf.GetNumMessages) then return end
    smf:Clear()
    local total = cf:GetNumMessages()
    for m = math.max(1, total - BACKFILL), total do
        local msg, r, g, b = cf:GetMessageInfo(m)
        if msg then self:AddLine(smf, msg, r, g, b, false) end
    end
end

function Chat:HookMirror(i)
    local cf = _G["ChatFrame" .. i]
    if not cf or self.mirrored[i] then return end
    self.mirrored[i] = true
    hooksecurefunc(cf, "AddMessage", function(_, msg, r, g, b)
        local smf = Chat.smf[i]
        if Chat.active and smf and msg then Chat:AddLine(smf, msg, r, g, b, true) end
    end)
end

function Chat:GetSMF(i)
    local s = self.smf[i]
    if s then return s end

    s = CreateFrame("ScrollingMessageFrame", nil, self.win)
    s:SetPoint("TOPLEFT", RAIL_W + 8, -(HEADER_H + 8))
    s:SetPoint("BOTTOMRIGHT", -8, FOOTER_H + 4)
    s:SetFont(Font(), self:GetSetting("fontSize") or 13, "")
    s:SetShadowOffset(1, -1)
    s:SetShadowColor(0, 0, 0, 0.9)
    s:SetJustifyH("LEFT")
    s:SetFading(false)
    s:SetMaxLines(MAX_LINES)
    if s.SetSpacing then s:SetSpacing(self:GetSetting("messageSpacing") or 4) end
    s:SetFrameLevel(self.win:GetFrameLevel() + 5)
    s:SetHyperlinksEnabled(true)
    s:EnableMouse(true)
    s:EnableMouseWheel(true)

    s:SetScript("OnHyperlinkClick", function(_, link, text, button)
        if not Util.IsSecret(link) then
            local url = link:match("^jugourl:(.+)$")
            if url then
                Chat:ShowURL(url)
                return
            end
        end
        pcall(SetItemRef, link, text, button, _G["ChatFrame" .. i] or _G.ChatFrame1)
    end)
    s:SetScript("OnHyperlinkEnter", function(frame, link)
        if Util.IsSecret(link) then return end
        local kind = link:match("^(%a+):")
        if kind and TIP_TYPES[kind] then
            GameTooltip:SetOwner(frame, "ANCHOR_CURSOR")
            pcall(GameTooltip.SetHyperlink, GameTooltip, link)
            GameTooltip:Show()
        end
    end)
    s:SetScript("OnHyperlinkLeave", function(frame)
        if GameTooltip:GetOwner() == frame then GameTooltip:Hide() end
    end)
    s:SetScript("OnMouseWheel", function(frame, delta)
        local steps = IsControlKeyDown() and 10 or 3
        if IsShiftKeyDown() then
            if delta > 0 then frame:ScrollToTop() else frame:ScrollToBottom() end
        else
            for _ = 1, steps do
                if delta > 0 then frame:ScrollUp() else frame:ScrollDown() end
            end
        end
    end)
    s:Hide()

    self.smf[i] = s
    self:Backfill(i)
    self:HookMirror(i)
    return s
end

-- ---- tabs ------------------------------------------------------------------------------------------------------
function Chat:OnTabClick(i, button)
    self:SelectTab(i)
    if button == "RightButton" then
        -- Blizzard's tab context menu (rename / font size / filters / settings),
        -- opened on the hidden real tab.
        local tab = _G["ChatFrame" .. i .. "Tab"]
        if tab and FCF_Tab_OnClick then pcall(FCF_Tab_OnClick, tab, "RightButton") end
    end
end

function Chat:CreateTab()
    local win = self.win
    local tab = CreateFrame("Button", nil, win)
    tab:SetHeight(HEADER_H)
    tab:SetFrameLevel(win:GetFrameLevel() + 10)
    tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    tab.text = tab:CreateFontString(nil, "OVERLAY")
    tab.text:SetPoint("CENTER", 0, 0)
    tab.pill = tab:CreateTexture(nil, "BACKGROUND")
    tab.pill:SetPoint("TOPLEFT", 2, -4)
    tab.pill:SetPoint("BOTTOMRIGHT", -2, 4)
    tab.pill:SetTexture(WHITE)
    tab.underline = tab:CreateTexture(nil, "OVERLAY")
    tab.underline:SetHeight(2)
    tab.underline:SetPoint("BOTTOMLEFT", 4, 1)
    tab.underline:SetPoint("BOTTOMRIGHT", -4, 1)
    tab.underline:SetTexture(WHITE)

    tab:SetScript("OnClick", function(t, button) Chat:OnTabClick(t.chatIndex, button) end)
    tab:SetScript("OnEnter", function(t)
        if Chat.selected ~= t.chatIndex then t.text:SetTextColor(Theme()) end
    end)
    tab:SetScript("OnLeave", function() Chat:PaintTabs() end)
    return tab
end

function Chat:BuildPlusButton()
    if self.plusBtn then return self.plusBtn end
    local plus = CreateFrame("Button", nil, self.win)
    plus:SetSize(22, HEADER_H)
    plus:SetFrameLevel(self.win:GetFrameLevel() + 10)
    local pt = plus:CreateFontString(nil, "OVERLAY")
    pt:SetFont(Font(), 16, "OUTLINE")
    pt:SetPoint("CENTER", 0, 0)
    pt:SetText("+")
    pt:SetTextColor(TAB_DIM[1], TAB_DIM[2], TAB_DIM[3])
    plus:SetScript("OnEnter", function() pt:SetTextColor(Theme()) end)
    plus:SetScript("OnLeave", function() pt:SetTextColor(TAB_DIM[1], TAB_DIM[2], TAB_DIM[3]) end)
    plus:SetScript("OnClick", function()
        if FCF_OpenNewWindow then FCF_OpenNewWindow() end
    end)
    self.plusBtn = plus
    return plus
end

function Chat:BuildTabs()
    if not self.win then return end
    for _, t in ipairs(self.tabs) do t:Hide() end

    local x, n = RAIL_W + 8, 0
    self.tabIndexes = {}
    for i = 1, NUM do
        local cf = _G["ChatFrame" .. i]
        local name, shown, docked = WindowInfo(i)
        if i == 1 and (not name or name == "") then name = _G.GENERAL or "General" end
        if cf and name and name ~= "" and (i == 1 or docked or shown or i == 2 or cf.isDocked) then
            n = n + 1
            local tab = self.tabs[n]
            if not tab then
                tab = self:CreateTab()
                self.tabs[n] = tab
            end
            tab.chatIndex = i
            tab.text:SetFont(Font(), 13, "")
            tab.text:SetText(name)
            tab:SetWidth(tab.text:GetStringWidth() + 22)
            tab:ClearAllPoints()
            tab:SetPoint("TOPLEFT", x, -3)
            tab:Show()
            x = x + tab:GetWidth() + 2
            self.tabIndexes[#self.tabIndexes + 1] = i
        end
    end

    local plus = self:BuildPlusButton()
    plus:ClearAllPoints()
    plus:SetPoint("TOPLEFT", x, -3)
    plus:Show()

    -- a closed window must not stay selected
    local valid = false
    for _, i in ipairs(self.tabIndexes) do
        if i == self.selected then valid = true end
    end
    if not valid and self.tabIndexes[1] then
        self:SelectTab(self.tabIndexes[1])
    else
        self:PaintTabs()
    end
end

function Chat:PaintTabs()
    local r, g, b = Theme()
    for _, tab in ipairs(self.tabs) do
        if tab:IsShown() then
            if tab.chatIndex == self.selected then
                tab.text:SetTextColor(1, 1, 1)
                tab.pill:SetVertexColor(r, g, b, 0.12)
                tab.underline:SetVertexColor(r, g, b, 1)
                tab.underline:Show()
            else
                tab.text:SetTextColor(TAB_DIM[1], TAB_DIM[2], TAB_DIM[3])
                tab.pill:SetVertexColor(1, 1, 1, 0)
                tab.underline:Hide()
            end
        end
    end
end

function Chat:SelectTab(i)
    if not self.win then return end
    self.selected = i
    for idx, s in pairs(self.smf) do s:SetShown(idx == i) end
    local s = self:GetSMF(i)
    s:Show()
    s:ScrollToBottom()
    self:PaintTabs()
end

-- ---- copy / search window --------------------------------------------------------------------------------------
local function Panel(name, w, h, strata)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(w, h)
    f:SetFrameStrata(strata or "DIALOG")
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    f:SetBackdropColor(0.04, 0.043, 0.05, 0.98)
    f:SetBackdropBorderColor(Theme())
    return f
end

-- Lines of the selected tab as plain text, optionally filtered.
function Chat:CollectLines(filter)
    local source = self.smf[self.selected or 1] or _G["ChatFrame" .. (self.selected or 1)]
    if not (source and source.GetNumMessages) then source = _G.ChatFrame1 end
    local lines = {}
    if not (source and source.GetNumMessages) then return lines end
    local needle = filter and filter ~= "" and filter:lower() or nil
    for i = 1, source:GetNumMessages() do
        local msg = source:GetMessageInfo(i)
        if type(msg) == "string" and not Util.IsSecret(msg) then
            local text = Strip(msg)
            if not needle or text:lower():find(needle, 1, true) then
                lines[#lines + 1] = text
            end
        end
    end
    return lines
end

function Chat:FillCopy(highlight)
    local f = self.copyFrame
    if not f then return end
    f.edit:SetText(table.concat(self:CollectLines(f.search:GetText()), "\n"))
    if highlight then
        f.edit:HighlightText()
        f.edit:SetFocus()
    end
end

function Chat:BuildCopyFrame()
    local f = Panel("JugoUI_ChatCopy", 560, 380)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)

    local search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    search:SetSize(240, 20)
    search:SetPoint("TOPLEFT", 16, -6)
    search:SetAutoFocus(false)
    search:SetScript("OnEscapePressed", function(e) e:ClearFocus() end)
    search:SetScript("OnTextChanged", function() Chat:FillCopy(false) end)
    f.search = search

    local hint = f:CreateFontString(nil, "OVERLAY")
    hint:SetFont(Font(), 10, "")
    hint:SetPoint("LEFT", search, "RIGHT", 10, 0)
    hint:SetTextColor(TAB_DIM[1], TAB_DIM[2], TAB_DIM[3])
    hint:SetText(JugoUI.T and JugoUI.T("Suchen · Strg+C zum Kopieren") or "Suchen · Strg+C zum Kopieren")

    local scroll = CreateFrame("ScrollFrame", "JugoUI_ChatCopyScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -32)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetFontObject(_G.ChatFontNormal)
    edit:SetWidth(510)
    edit:SetAutoFocus(false)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    scroll:SetScrollChild(edit)
    f.edit = edit

    self.copyFrame = f
    return f
end

function Chat:ToggleCopy()
    local f = self.copyFrame
    if f and f:IsShown() then
        f:Hide()
        return
    end
    f = f or self:BuildCopyFrame()
    f:SetBackdropBorderColor(Theme())
    f.search:SetText("")
    f:Show()
    self:FillCopy(true)
end

-- Click on a link in the chat: show it in a small box, ready for Ctrl+C.
function Chat:ShowURL(url)
    local f = self.urlFrame
    if not f then
        f = Panel("JugoUI_ChatURL", 440, 70)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
        f:EnableMouse(true)
        local label = f:CreateFontString(nil, "OVERLAY")
        label:SetFont(Font(), 11, "")
        label:SetPoint("TOPLEFT", 12, -10)
        label:SetText(JugoUI.T and JugoUI.T("Link - Strg+C zum Kopieren") or "Link - Strg+C zum Kopieren")
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
        local edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        edit:SetSize(410, 22)
        edit:SetPoint("BOTTOMLEFT", 16, 10)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function() f:Hide() end)
        edit:SetScript("OnEnterPressed", function() f:Hide() end)
        -- read-only: any edit snaps back to the link
        edit:SetScript("OnTextChanged", function(e, user)
            if user then
                e:SetText(f.url or "")
                e:HighlightText()
            end
        end)
        f.edit = edit
        self.urlFrame = f
    end
    f.url = url
    f:SetBackdropBorderColor(Theme())
    f.edit:SetText(url)
    f:Show()
    f.edit:SetFocus()
    f.edit:HighlightText()
end

-- ---- look ---------------------------------------------------------------------------------------------------------
function Chat:PaintBackground()
    if not self.win then return end
    local a = self:GetSetting("bgAlpha") or 0.9
    self.win:SetBackdropColor(0.045, 0.048, 0.056, a)
    for _, e in ipairs(self.bg) do
        Util.SetGradient(e[1], e[2], e[3], e[4], e[5], a, e[6], e[7], e[8], a)
    end
end

-- Everything that carries the theme colour (also called by Skins on a theme change).
function Chat:ApplyThemeBorder()
    if not self.win then return end
    local r, g, b = Theme()
    Util.SetGradient(self.accent, "HORIZONTAL", r, g, b, 0.9, r, g, b, 0.9)
    self.corner:SetVertexColor(r, g, b, 0)   -- flat style: no corner glow
    if self.socialBadge then self.socialBadge:SetTextColor(r, g, b) end
    self:PaintEditBox()
    self:PaintTabs()
end

-- Class colours in chat names: the CVar forces them on; switching the option off
-- (or the module) puts back what the player had.
function Chat:ApplyClassColors()
    if not (GetCVar and SetCVar) then return end
    if self:GetSetting("classColors") ~= false then
        local cur = GetCVar("chatClassColorOverride")
        if cur ~= "0" then
            if self.prevClassOverride == nil then self.prevClassOverride = cur end
            pcall(SetCVar, "chatClassColorOverride", "0")
        end
    else
        self:RestoreClassColors()
    end
end

function Chat:RestoreClassColors()
    local prev = self.prevClassOverride
    if prev == nil then return end
    self.prevClassOverride = nil
    if GetCVar("chatClassColorOverride") == "0" then
        pcall(SetCVar, "chatClassColorOverride", prev)
    end
end

function Chat:ApplyLook()
    if not self.win then return end
    local size = self:GetSetting("fontSize") or 13
    local spacing = self:GetSetting("messageSpacing") or 4
    for _, s in pairs(self.smf) do
        s:SetFont(Font(), size, "")
        if s.SetSpacing then s:SetSpacing(spacing) end
    end
    local eb = self:EditBox()
    if eb and self.active then eb:SetFont(Font(), size + 1, "") end

    self:PaintBackground()
    self.watermark:SetShown(self:GetSetting("watermark") ~= false)
    self:LayoutRail()
    self:ApplyClassColors()
    self:ApplyThemeBorder()
end

-- ---- hooks + events ---------------------------------------------------------------------------------------------------
function Chat:QueueRebuild(delay)
    if self.rebuildQueued then return end
    self.rebuildQueued = true
    C_Timer.After(delay or 0.1, function()
        self.rebuildQueued = false
        if self.active then self:Rebuild() end
    end)
end

function Chat:Rebuild()
    self:HideBlizzardChat()
    self:AnchorEditBox()
    self:BuildTabs()
end

function Chat:OnWindowsChanged() self:QueueRebuild(0.1) end
function Chat:OnWorld() self:QueueRebuild(0.5) end

-- Installed once; every hook checks Chat.active.
function Chat:InstallHooks()
    if self.hooked then return end
    self.hooked = true
    local function rebuild() if Chat.active then Chat:QueueRebuild(0.1) end end
    Hook(_G, "FCF_OpenNewWindow", rebuild)
    Hook(_G, "FCF_Close", rebuild)
    Hook(_G, "FCF_SetWindowName", rebuild)

    local function anchor(eb)
        if Chat.active and eb == _G.ChatFrame1EditBox then Chat:AnchorEditBox() end
    end
    -- 12.x moved the edit box handling into ChatFrameUtil; older clients have the globals
    Hook(_G, "ChatEdit_ActivateChat", anchor)
    Hook(_G, "ChatEdit_DeactivateChat", anchor)
    Hook(_G.ChatFrameUtil, "ActivateChat", anchor)
    Hook(_G.ChatFrameUtil, "DeactivateChat", anchor)
end

-- ---- lifecycle -----------------------------------------------------------------------------------------------------------
function Chat:OnEnable()
    self.active = true
    self:InstallHooks()
    self:BuildWindow():Show()
    self:HideBlizzardChat()
    self:SkinEditBox()
    self:ApplyLook()
    self:BuildTabs()
    self:SelectTab(self.selected or 1)
    -- after an off / on cycle the hidden displays missed the messages in between
    for i in pairs(self.smf) do self:Backfill(i) end
    self:UpdateSocialBadge()

    self:RegisterEventSafe("PLAYER_ENTERING_WORLD", "OnWorld")
    self:RegisterEventSafe("UPDATE_CHAT_WINDOWS", "OnWindowsChanged")
    self:RegisterEventSafe("UPDATE_FLOATING_CHAT_WINDOWS", "OnWindowsChanged")
    self:RegisterEventSafe("FRIENDLIST_UPDATE", "UpdateSocialBadge")
    self:RegisterEventSafe("BN_FRIEND_INFO_CHANGED", "UpdateSocialBadge")
    self:RegisterEventSafe("BN_FRIEND_ACCOUNT_ONLINE", "UpdateSocialBadge")
    self:RegisterEventSafe("BN_FRIEND_ACCOUNT_OFFLINE", "UpdateSocialBadge")

    -- the chat windows may not be loaded yet at login
    self:QueueRebuild(0.5)
end

function Chat:OnDisable()
    self.active = false
    if self.win then self.win:Hide() end
    if self.copyFrame then self.copyFrame:Hide() end
    if self.urlFrame then self.urlFrame:Hide() end
    self:RestoreEditBox()
    self:ReleaseBlizzardChat()
    self:RestoreClassColors()
end

-- Profile change / login: re-read everything.
function Chat:OnUpdate()
    if not self.active then return end
    self:PlaceWindow()
    self:ApplyLook()
    self:Rebuild()
end

-- Called by the config widgets.
function Chat:ApplySettings()
    local wasActive = self.active
    -- a fresh enable has just applied everything; only a running module re-reads
    if self:Sync() and wasActive and self.active then
        self:ApplyLook()
    end
end
