-- JugoUI Config -- the window
-- Header (logo, search, actions), navigation rail, breadcrumb, panel scroll area,
-- search results and footer. The panels themselves come from Kit.lua.

local ADDON_NAME, JugoUI = ...
local Config = JugoUI.Config
local D = JugoUI.Design
local DC = D.colors
local T = Config.T
local FONT = D.font.normal

local WIN_W, WIN_H = 920, 720
local NAV_W = 168
local RESULT_ROWS = 14

local function Theme() return Config.GetTheme() end

-- ============================================================================
-- Small widgets
-- ============================================================================
-- Slim scroll indicator instead of Blizzard's arrow chrome; the wheel still scrolls.
local function SlimScrollbar(scroll)
    local bar = scroll.ScrollBar or (scroll.GetName and scroll:GetName() and _G[scroll:GetName() .. "ScrollBar"])
    if type(bar) ~= "table" then return end
    for _, key in ipairs({ "ScrollUpButton", "ScrollDownButton", "Back", "Forward", "Track" }) do
        local child = bar[key]
        if child then
            child:SetAlpha(0)
            if child.EnableMouse then child:EnableMouse(false) end
        end
    end
    bar:SetWidth(8)
    bar:SetAlpha(0.35)
    local thumb = bar.GetThumbTexture and bar:GetThumbTexture()
    if thumb then
        thumb:SetTexture(D.WHITE)
        thumb:SetVertexColor(1, 1, 1, 0.22)
        thumb:SetSize(3, 44)
    end
end
Config.SlimScrollbar = SlimScrollbar

-- The coloured buttons in the header.
local function HeaderButton(header, text, tooltip, onClick, x, color)
    text, tooltip = T(text), T(tooltip)
    local btn = CreateFrame("Button", nil, header, "BackdropTemplate")
    btn:SetSize(68, 24)
    btn:SetPoint("RIGHT", x, 0)
    btn:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = 1 })
    btn:SetBackdropColor(DC.card[1], DC.card[2], DC.card[3], 1)
    btn:SetBackdropBorderColor(1, 1, 1, 0.10)

    local label = btn:CreateFontString(nil, "OVERLAY")
    label:SetFont(FONT, D.font.small, "")
    label:SetPoint("CENTER")
    label:SetText(text)
    label:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)

    btn:SetScript("OnClick", onClick)
    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(color.r * 0.22, color.g * 0.22, color.b * 0.22, 1)
        self:SetBackdropBorderColor(color.r, color.g, color.b, 0.85)
        label:SetTextColor(color.r, color.g, color.b, 1)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(tooltip, 1, 1, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(DC.card[1], DC.card[2], DC.card[3], 1)
        self:SetBackdropBorderColor(1, 1, 1, 0.10)
        label:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)
        GameTooltip:Hide()
    end)
    return btn
end

-- ============================================================================
-- The window
-- ============================================================================
function Config:CreateFrame()
    if self.frame then return self.frame end
    local r, g, b = Theme()

    local frame = CreateFrame("Frame", "JugoUI_ConfigFrame", UIParent, "BackdropTemplate")
    frame:SetSize(WIN_W, WIN_H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetFrameLevel(100)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    D.Shadow(frame, 18, 0.6)
    D.Gloss(frame, "window", false)

    -- Optional painted background / border (skin slots settings/background + border)
    if Config.Get("skins", "customFrame", false) and JugoUI.Skin then
        local bg = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
        bg:SetPoint("TOPLEFT", 1, -1)
        bg:SetPoint("BOTTOMRIGHT", -1, 1)
        bg:SetTexture(JugoUI.Skin:Tex("settings", "background"))
        frame.skinBG = bg
        local border = frame:CreateTexture(nil, "OVERLAY", nil, 7)
        border:SetPoint("TOPLEFT", -8, 8)
        border:SetPoint("BOTTOMRIGHT", 8, -8)
        border:SetTexture(JugoUI.Skin:Tex("settings", "border"))
        frame.skinBorder = border
    end

    self.frame = frame
    self:CreateTitleBar(frame)
    self:CreateNavigation(frame)
    self:CreateContent(frame)
    self:CreateFooter(frame)

    frame:SetScript("OnHide", function() self:ClearSearch() end)
    frame:Hide()
    tinsert(UISpecialFrames, "JugoUI_ConfigFrame")
    return frame
end

-- ---- header ---------------------------------------------------------------------------------------------------------------
function Config:CreateTitleBar(frame)
    local r, g, b = Theme()
    local header = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    header:SetHeight(64)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, 0)
    D.Gloss(header, "panel", true)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)

    local glow = header:CreateTexture(nil, "ARTWORK", nil, 1)
    glow:SetHeight(16)
    glow:SetPoint("BOTTOMLEFT", 0, 0)
    glow:SetPoint("BOTTOMRIGHT", 0, 0)
    glow:SetTexture(D.WHITE)
    glow:SetBlendMode("ADD")

    local accent = header:CreateTexture(nil, "OVERLAY", nil, 3)
    accent:SetHeight(2)
    accent:SetPoint("BOTTOMLEFT", 0, 0)
    accent:SetPoint("BOTTOMRIGHT", 0, 0)
    accent:SetTexture(D.WHITE)

    -- logo mark
    local logo = CreateFrame("Frame", nil, header, "BackdropTemplate")
    logo:SetSize(34, 34)
    logo:SetPoint("LEFT", 18, 1)
    logo:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = 1 })
    local letter = logo:CreateFontString(nil, "OVERLAY")
    letter:SetFont(FONT, 17, "")
    letter:SetPoint("CENTER", 0, 0)

    local title = header:CreateFontString(nil, "OVERLAY")
    title:SetFont(FONT, 18, "")
    title:SetPoint("LEFT", logo, "RIGHT", 12, 6)

    self:OnTheme(function()
        local tr, tg, tb = Theme()
        JugoUI.Util.SetGradient(glow, "VERTICAL", tr, tg, tb, 0, tr, tg, tb, 0.14)
        JugoUI.Util.SetGradient(accent, "HORIZONTAL", tr, tg, tb, 0.9, tr, tg, tb, 0.1)
        logo:SetBackdropColor(tr * 0.20, tg * 0.20, tb * 0.20, 1)
        logo:SetBackdropBorderColor(tr, tg, tb, 0.5)
        letter:SetText(string.format("|cff%02x%02x%02xJ|r", tr * 255, tg * 255, tb * 255))
        title:SetText(string.format("|cff%02x%02x%02xJugo|r|cffffffffUI|r", tr * 255, tg * 255, tb * 255))
    end)()

    local subtitle = header:CreateFontString(nil, "OVERLAY")
    subtitle:SetFont(FONT, 10, "")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -2)
    subtitle:SetText("|cff6a6a72Settings|r")

    local version = header:CreateFontString(nil, "OVERLAY")
    version:SetFont(FONT, 10, "")
    version:SetPoint("LEFT", title, "RIGHT", 10, 0)
    version:SetText(string.format("|cff9a9aa6v%s|r", JugoUI.VERSION or "1.0"))

    self:CreateSearchBox(header)

    -- actions, right to left: Unlock All, Lock All, Reload, Reset
    HeaderButton(header, "Unlock All", "Alle Elemente entsperren (Fenster schließt, dann ziehen)", function()
        self:UnlockAll()
        self.frame:Hide()
    end, -55, { r = 0.3, g = 0.85, b = 0.45 })
    HeaderButton(header, "Lock All", "Alle Elemente wieder sperren", function() self:LockAll() end,
        -130, { r = 0.7, g = 0.7, b = 0.75 })
    HeaderButton(header, "Neu laden", "Einstellungen übernehmen und UI neu laden", function()
        JugoUI.Util.Print("Einstellungen werden übernommen, UI lädt neu …")
        ReloadUI()
    end, -205, { r = 0.9, g = 0.7, b = 0.2 })
    HeaderButton(header, "Zurücksetzen", "Alle Einstellungen auf Standard zurücksetzen", function()
        StaticPopup_Show("JUGOUI_RESET_CONFIRM")
    end, -280, { r = 0.8, g = 0.3, b = 0.3 })

    -- close
    local close = CreateFrame("Button", nil, header, "BackdropTemplate")
    close:SetSize(32, 32)
    close:SetPoint("RIGHT", -15, 0)
    close:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = 1 })
    close:SetBackdropColor(DC.card[1], DC.card[2], DC.card[3], 1)
    close:SetBackdropBorderColor(1, 1, 1, 0.10)
    local cross = close:CreateFontString(nil, "OVERLAY")
    cross:SetFont(FONT, 16, "")
    cross:SetPoint("CENTER", 0, 0)
    cross:SetText("×")
    cross:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)
    close:SetScript("OnClick", function() frame:Hide() end)
    close:SetScript("OnEnter", function(self)
        self:SetBackdropColor(DC.danger[1] * 0.25, DC.danger[2] * 0.25, DC.danger[3] * 0.25, 1)
        self:SetBackdropBorderColor(DC.danger[1], DC.danger[2], DC.danger[3], 0.85)
        cross:SetTextColor(DC.danger[1], DC.danger[2], DC.danger[3], 1)
    end)
    close:SetScript("OnLeave", function(self)
        self:SetBackdropColor(DC.card[1], DC.card[2], DC.card[3], 1)
        self:SetBackdropBorderColor(1, 1, 1, 0.10)
        cross:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)
    end)

    self.header = header
end

function Config:CreateSearchBox(header)
    local r, g, b = Theme()
    local box = CreateFrame("EditBox", "JugoUI_SearchBox", header, "BackdropTemplate")
    box:SetSize(150, 26)
    box:SetPoint("RIGHT", -360, 0)
    box:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = 1 })
    box:SetBackdropColor(DC.input[1], DC.input[2], DC.input[3], 1)
    box:SetBackdropBorderColor(1, 1, 1, 0.12)
    box:SetFont(FONT, 11, "")
    box:SetTextColor(1, 1, 1)
    box:SetTextInsets(28, 8, 0, 0)
    box:SetAutoFocus(false)
    box:SetMaxLetters(50)
    box:EnableMouse(true)

    local icon = box:CreateTexture(nil, "OVERLAY")
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", 8, 0)
    icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    icon:SetVertexColor(0.6, 0.6, 0.6)

    local placeholder = box:CreateFontString(nil, "OVERLAY")
    placeholder:SetFont(FONT, 11, "")
    placeholder:SetPoint("LEFT", 28, 0)
    placeholder:SetText(T("Search settings..."))
    placeholder:SetTextColor(0.4, 0.4, 0.4)

    local clear = CreateFrame("Button", nil, box)
    clear:SetSize(16, 16)
    clear:SetPoint("RIGHT", -6, 0)
    clear:Hide()
    local cross = clear:CreateFontString(nil, "OVERLAY")
    cross:SetFont(FONT, 14, "OUTLINE")
    cross:SetPoint("CENTER", 0, 1)
    cross:SetText("×")
    cross:SetTextColor(0.5, 0.5, 0.5)
    clear:SetScript("OnClick", function() box:SetText("") box:ClearFocus() end)
    clear:SetScript("OnEnter", function() cross:SetTextColor(1, 1, 1) end)
    clear:SetScript("OnLeave", function() cross:SetTextColor(0.5, 0.5, 0.5) end)

    box:SetScript("OnEditFocusGained", function(self)
        local tr, tg, tb = Theme()
        self:SetBackdropBorderColor(tr, tg, tb, 1)
        icon:SetVertexColor(tr, tg, tb)
        placeholder:Hide()
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self:SetBackdropBorderColor(1, 1, 1, 0.12)
        icon:SetVertexColor(0.6, 0.6, 0.6)
        if self:GetText() == "" then placeholder:Show() end
    end)
    box:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnTextChanged", function(self)
        local text = self:GetText()
        if text == "" then
            placeholder:SetShown(not self:HasFocus())
            clear:Hide()
            Config:HideResults()
        else
            placeholder:Hide()
            clear:Show()
            Config:ShowResults(text)
        end
    end)

    self.searchBox = box
end

-- ---- navigation ------------------------------------------------------------------------------------------------------
function Config:CreateNavigation(frame)
    local r, g, b = Theme()
    local container = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    container:SetWidth(NAV_W)
    container:SetPoint("TOPLEFT", 0, -60)
    container:SetPoint("BOTTOMLEFT", 0, 25)
    container:SetBackdrop({ bgFile = D.WHITE })
    container:SetBackdropColor(0.030, 0.032, 0.040, 1)
    local gradient = container:CreateTexture(nil, "BACKGROUND", nil, 1)
    gradient:SetAllPoints()
    gradient:SetTexture(D.WHITE)
    JugoUI.Util.SetGradient(gradient, "VERTICAL", 0.075, 0.080, 0.090, 1, 0.030, 0.032, 0.040, 1)
    local edge = container:CreateTexture(nil, "ARTWORK")
    edge:SetWidth(1)
    edge:SetPoint("TOPRIGHT", 0, 0)
    edge:SetPoint("BOTTOMRIGHT", 0, 0)
    edge:SetColorTexture(1, 1, 1, 0.06)

    local scroll = CreateFrame("ScrollFrame", nil, container, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -5)
    scroll:SetPoint("BOTTOMRIGHT", 0, 5)
    SlimScrollbar(scroll)

    local rail = CreateFrame("Frame", nil, scroll)
    rail:SetWidth(NAV_W)
    scroll:SetScrollChild(rail)

    self.nav = {}
    local y, lastGroup = -8, nil
    for _, cat in ipairs(self:VisibleCategories()) do
        if cat.group ~= lastGroup then
            local caption = rail:CreateFontString(nil, "OVERLAY")
            caption:SetFont(FONT, 8, "")
            caption:SetPoint("TOPLEFT", 14, y - (lastGroup and 8 or 2))
            caption:SetText(T(cat.group))
            caption:SetTextColor(0.56, 0.58, 0.64, 1)
            y = y - (lastGroup and 22 or 16)
        end
        lastGroup = cat.group

        local btn = CreateFrame("Button", nil, rail)
        btn:SetSize(156, 26)
        btn:SetPoint("TOPLEFT", 6, y)

        btn.glow = btn:CreateTexture(nil, "BACKGROUND", nil, -2)
        btn.glow:SetPoint("TOPLEFT", -6, 6)
        btn.glow:SetPoint("BOTTOMRIGHT", 6, -6)
        btn.glow:SetTexture(JugoUI.Media.textures.hqGlow or JugoUI.Media.textures.glow or D.WHITE)
        btn.glow:SetBlendMode("ADD")
        btn.glow:SetVertexColor(r, g, b, 0)

        btn.hover = btn:CreateTexture(nil, "BACKGROUND")
        btn.hover:SetAllPoints()
        btn.hover:SetColorTexture(1, 1, 1, 0.06)
        btn.hover:SetAlpha(0)

        btn.active = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
        btn.active:SetAllPoints()
        btn.active:SetTexture(D.WHITE)
        JugoUI.Util.SetGradient(btn.active, "HORIZONTAL", r, g, b, 0.22, r, g, b, 0.04)
        btn.active:SetAlpha(0)

        btn.notch = btn:CreateTexture(nil, "ARTWORK")
        btn.notch:SetSize(3, 22)
        btn.notch:SetPoint("LEFT", -7, 0)
        btn.notch:SetColorTexture(r, g, b, 1)
        btn.notch:SetAlpha(0)

        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        btn.icon:SetSize(22, 22)
        btn.icon:SetPoint("LEFT", 7, 0)
        btn.icon:SetTexture(cat.icon)
        btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        btn.text = btn:CreateFontString(nil, "OVERLAY")
        btn.text:SetFont(FONT, 11, "")
        btn.text:SetPoint("LEFT", btn.icon, "RIGHT", 9, 0)
        btn.text:SetText(T(cat.name))
        btn.text:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)

        btn.id = cat.id
        btn:SetScript("OnEnter", function(self)
            if Config.currentCategory ~= self.id then
                self.hover:SetAlpha(1)
                self.text:SetTextColor(0.95, 0.96, 1, 1)
                self.icon:SetAlpha(1)
            end
        end)
        btn:SetScript("OnLeave", function(self)
            if Config.currentCategory ~= self.id then
                self.hover:SetAlpha(0)
                self.text:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)
                self.icon:SetAlpha(0.85)
            end
        end)
        btn:SetScript("OnClick", function(self)
            Config:ClearSearch()
            Config:ShowCategory(self.id)
        end)

        self.nav[cat.id] = btn
        y = y - 28
    end
    rail:SetHeight(-y + 16)
    self.navContainer = container
end

function Config:PaintNav(activeId)
    local r, g, b = Theme()
    for id, btn in pairs(self.nav) do
        local on = id == activeId
        JugoUI.Util.SetGradient(btn.active, "HORIZONTAL", r, g, b, 0.22, r, g, b, 0.04)
        btn.active:SetAlpha(on and 1 or 0)
        btn.hover:SetAlpha(0)
        btn.notch:SetAlpha(on and 1 or 0)
        btn.notch:SetColorTexture(r, g, b, 1)
        btn.glow:SetVertexColor(r, g, b, on and 0.28 or 0)
        btn.icon:SetAlpha(on and 1 or 0.85)
        local c = on and DC.text or DC.textDim
        btn.text:SetTextColor(c[1], c[2], c[3], 1)
    end
end

-- ---- content ------------------------------------------------------------------------------------------------------------
function Config:CreateContent(frame)
    local r, g, b = Theme()
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", self.navContainer, "TOPRIGHT", 0, 5)
    content:SetPoint("BOTTOMRIGHT", -1, 25)

    -- breadcrumb: big category icon + name + description
    local crumb = CreateFrame("Frame", nil, content)
    crumb:SetHeight(52)
    crumb:SetPoint("TOPLEFT", 0, 0)
    crumb:SetPoint("TOPRIGHT", 0, 0)
    local band = crumb:CreateTexture(nil, "BACKGROUND")
    band:SetAllPoints()
    band:SetTexture(D.WHITE)
    self:OnTheme(function()
        local tr, tg, tb = Theme()
        JugoUI.Util.SetGradient(band, "HORIZONTAL", tr, tg, tb, 0.10, tr, tg, tb, 0)
    end)()
    local icon = crumb:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("LEFT", 16, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local name = crumb:CreateFontString(nil, "OVERLAY")
    name:SetFont(FONT, 16, "OUTLINE")
    name:SetPoint("TOPLEFT", 58, -10)
    name:SetTextColor(1, 1, 1)
    local desc = crumb:CreateFontString(nil, "OVERLAY")
    desc:SetFont(FONT, 10, "")
    desc:SetPoint("TOPLEFT", 58, -30)
    desc:SetTextColor(0.70, 0.72, 0.78)
    local line = crumb:CreateTexture(nil, "ARTWORK")
    line:SetPoint("BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", 0, 0)
    line:SetHeight(1)
    line:SetColorTexture(1, 1, 1, 0.07)
    self.crumb = { icon = icon, title = name, desc = desc }

    local scroll = CreateFrame("ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -58)
    scroll:SetPoint("BOTTOMRIGHT", -22, 6)
    SlimScrollbar(scroll)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(820, 600)
    scroll:SetScrollChild(child)
    self.scrollFrame, self.scrollChild = scroll, child

    self:CreateResults(content)
end

function Config:CreateFooter(frame)
    local footer = CreateFrame("Frame", nil, frame)
    footer:SetHeight(24)
    footer:SetPoint("BOTTOMLEFT", 1, 1)
    footer:SetPoint("BOTTOMRIGHT", -1, 1)
    local bg = footer:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(D.WHITE)
    JugoUI.Util.SetGradient(bg, "VERTICAL", 0.05, 0.052, 0.062, 1, 0.025, 0.027, 0.034, 1)
    local line = footer:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", 0, 0)
    line:SetHeight(1)
    line:SetColorTexture(1, 1, 1, 0.06)

    local left = footer:CreateFontString(nil, "OVERLAY")
    left:SetFont(FONT, 9, "")
    left:SetPoint("LEFT", 12, 0)
    left:SetText(string.format("|cff9a9aa6JugoUI v%s '%s'|r", JugoUI.VERSION or "1.0", JugoUI.VERSION_NAME or ""))
    local right = footer:CreateFontString(nil, "OVERLAY")
    right:SetFont(FONT, 9, "")
    right:SetPoint("RIGHT", -12, 0)
    right:SetText(T("|cff9a9aa6Unlock All = alles verschiebbar  ·  Änderungen meist sofort, Module nach Reload|r"))
end

-- ============================================================================
-- Showing a category
-- ============================================================================
function Config:ShowCategory(id, force)
    local cat = self.categoryById[id]
    if not cat or (cat.show and not cat.show()) then
        id = "general"
        cat = self.categoryById.general
    end
    self.currentCategory = id
    if not self.frame then return end

    local panel = self:GetPanel(id)
    if not force and self.shownPanel == panel and panel and panel.frame:IsShown() and not self.resultsShown then
        return
    end
    self:HideResults()

    self.crumb.icon:SetTexture(cat.icon)
    self.crumb.title:SetText(T(cat.name))
    self.crumb.desc:SetText(T(cat.desc or ""))
    self:PaintNav(id)

    if self.shownPanel and self.shownPanel ~= panel then self.shownPanel.frame:Hide() end
    self.shownPanel = panel
    if panel then
        panel.frame:Show()
        self:FitScroll(panel)
        self.scrollFrame:SetVerticalScroll(0)
        self:FadePanel(panel)
    end
end

function Config:FitScroll(panel)
    if self.scrollChild and panel and panel.height then
        self.scrollChild:SetHeight(math.max(420, panel.height + 60))
    end
end

-- Kit.lua calls this after a panel was re-laid-out (a section collapsed).
function Config:OnPanelResized(panel)
    if panel == self.shownPanel then self:FitScroll(panel) end
end

function Config:FadePanel(panel)
    if not panel.fade then
        local group = panel.frame:CreateAnimationGroup()
        local alpha = group:CreateAnimation("Alpha")
        alpha:SetFromAlpha(0)
        alpha:SetToAlpha(1)
        alpha:SetDuration(0.15)
        alpha:SetSmoothing("OUT")
        group:SetScript("OnFinished", function() panel.frame:SetAlpha(1) end)
        panel.fade = group
    end
    panel.frame:SetAlpha(0)
    panel.fade:Stop()
    panel.fade:Play()
end

-- ============================================================================
-- Search results
-- ============================================================================
function Config:CreateResults(content)
    local frame = CreateFrame("Frame", nil, content)
    frame:SetPoint("TOPLEFT", 12, -58)
    frame:SetPoint("BOTTOMRIGHT", -12, 6)
    frame:Hide()

    frame.title = frame:CreateFontString(nil, "OVERLAY")
    frame.title:SetFont(FONT, 11, "")
    frame.title:SetPoint("TOPLEFT", 4, -6)
    frame.title:SetTextColor(0.7, 0.72, 0.78)

    frame.rows = {}
    for i = 1, RESULT_ROWS do
        local row = CreateFrame("Button", nil, frame)
        row:SetSize(Config.ROW_W or 640, 34)
        row:SetPoint("TOPLEFT", 0, -26 - (i - 1) * 36)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetColorTexture(0.085, 0.088, 0.10, 0.92)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT", 8, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.label = row:CreateFontString(nil, "OVERLAY")
        row.label:SetFont(FONT, 12, "")
        row.label:SetPoint("TOPLEFT", 40, -5)
        row.label:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1)
        row.path = row:CreateFontString(nil, "OVERLAY")
        row.path:SetFont(FONT, 9, "")
        row.path:SetPoint("TOPLEFT", 40, -20)
        row.path:SetTextColor(0.62, 0.64, 0.70)
        row:SetScript("OnEnter", function(self) self.bg:SetColorTexture(0.12, 0.13, 0.15, 0.98) end)
        row:SetScript("OnLeave", function(self) self.bg:SetColorTexture(0.085, 0.088, 0.10, 0.92) end)
        row:SetScript("OnClick", function(self)
            if self.entry then
                Config:ClearSearch()
                Config:Reveal(self.entry)
            elseif self.category then
                Config:ClearSearch()
                Config:ShowCategory(self.category)
            end
        end)
        row:Hide()
        frame.rows[i] = row
    end
    frame.more = frame:CreateFontString(nil, "OVERLAY")
    frame.more:SetFont(FONT, 10, "")
    frame.more:SetTextColor(0.62, 0.64, 0.70)
    frame.more:Hide()

    self.results = frame
end

function Config:ShowResults(query)
    local result = self:Search(query)
    local frame = self.results
    local shown = 0
    local function Take()
        shown = shown + 1
        return frame.rows[shown]
    end

    for _, cat in ipairs(result.categories) do
        if shown >= RESULT_ROWS then break end
        local row = Take()
        row.entry, row.category = nil, cat.id
        row.icon:SetTexture(cat.icon)
        row.label:SetText(T(cat.name))
        row.path:SetText(T("Kategorie") .. " · " .. T(cat.desc or ""))
        row:Show()
    end
    local total = #result.categories + #result.settings
    for _, entry in ipairs(result.settings) do
        if shown >= RESULT_ROWS then break end
        local row = Take()
        local cat = self.categoryById[entry.cat]
        row.entry, row.category = entry, nil
        row.icon:SetTexture(cat and cat.icon)
        row.label:SetText(entry.label)
        row.path:SetText(T(cat and cat.name or "") .. "  ›  " .. entry.sectionTitle)
        row:Show()
    end
    for i = shown + 1, RESULT_ROWS do frame.rows[i]:Hide() end

    if total == 0 then
        frame.title:SetText(T("Keine Treffer."))
    else
        frame.title:SetText(string.format(T("%d Treffer"), total))
    end
    if total > shown then
        frame.more:ClearAllPoints()
        frame.more:SetPoint("TOPLEFT", 4, -26 - shown * 36 - 4)
        frame.more:SetText(string.format(T("… %d weitere – Suchbegriff verfeinern"), total - shown))
        frame.more:Show()
    else
        frame.more:Hide()
    end

    if self.shownPanel then self.shownPanel.frame:Hide() end
    self.scrollFrame:Hide()
    frame:Show()
    self.resultsShown = true
    return result
end

function Config:HideResults()
    if not self.resultsShown then return end
    self.resultsShown = false
    self.results:Hide()
    self.scrollFrame:Show()
    if self.shownPanel then self.shownPanel.frame:Show() end
end

function Config:ClearSearch()
    if self.searchBox and self.searchBox:GetText() ~= "" then
        self.searchBox:SetText("")        -- OnTextChanged hides the results
    end
    self:HideResults()
end
