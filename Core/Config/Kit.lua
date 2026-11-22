-- JugoUI Config -- layout engine and widgets
--
-- A panel is a vertical stack of collapsible sections; a section is a stack of
-- rows. Panel builders never see a coordinate:
--
--     Config:RegisterPanel("tooltip", function(P)
--         P:Header("Darstellung")
--         P:Slider("Skalierung", "tooltip", "scale", 70, 150, 5, 100, Apply)
--         P:Toggle("Dunkler Hintergrund", "tooltip", "darkBg", true, "Dunkles Theme", Apply)
--     end)
--
-- Every labelled row is also entered into Config.index, which is what the search
-- looks through.

local ADDON_NAME, JugoUI = ...
local Config = JugoUI.Config
local D = JugoUI.Design
local DC = D.colors
local T = Config.T
local Get, Set = Config.Get, Config.Set

local FONT = D.font.normal
local WHITE = D.WHITE
local CIRCLE = "Interface\\Masks\\CircleMaskScalable"

local PANEL_W = 670
local SEC_W = 666
local ROW_X = 13
local ROW_W = 640
local HEAD_H = 36
local COLLAPSED_H = 30
local SEC_PAD = 10
local SEC_GAP = 10

Config.ROW_W = ROW_W

local function Theme() return Config.GetTheme() end

-- ============================================================================
-- Panel
-- ============================================================================
local Panel = {}
Panel.__index = Panel
Config.Panel = Panel

function Config:BuildPanel(id, builder, parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", 0, 0)
    frame:SetSize(PANEL_W, 400)
    frame:Hide()

    local P = setmetatable({ id = id, frame = frame, sections = {}, accordion = true }, Panel)
    local ok, err = xpcall(function() builder(P) end, function(message)
        local handler = geterrorhandler()
        if handler then handler(("Config panel %s: %s"):format(id, tostring(message))) end
        return message
    end)
    if not ok then
        P:Header("Fehler")
        P:Desc("Dieses Panel konnte nicht aufgebaut werden: " .. tostring(err))
    end
    P:Finish()
    return P
end

-- ---- sections ---------------------------------------------------------------------------------------------------------
function Panel:CloseSection()
    local sec = self.open
    if not sec then return end
    self.open = nil
    self.lastButtons = nil
    sec.fullH = math.max(40, HEAD_H + sec.cursor + SEC_PAD)
    sec:SetHeight(sec.fullH)
    sec.content:SetHeight(math.max(1, sec.cursor))
end

-- Stack the sections, honouring collapsed ones. Sets self.height.
function Panel:Relayout()
    local y = 0
    for _, sec in ipairs(self.sections) do
        sec.top = y
        sec:ClearAllPoints()
        sec:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 2, -y)
        local height = sec.collapsed and COLLAPSED_H or (sec.fullH or 60)
        sec:SetHeight(height)
        sec.content:SetShown(not sec.collapsed)
        if sec.arrow then sec.arrow:SetText(sec.collapsed and "+" or "-") end
        y = y + height + SEC_GAP
    end
    self.height = y
    self.frame:SetHeight(math.max(1, y))
    if Config.OnPanelResized then Config:OnPanelResized(self) end
end

function Panel:Finish()
    self:CloseSection()
    self:Relayout()
end

function Panel:Header(title)
    self:CloseSection()
    local r, g, b = Theme()
    title = T(title)

    local sec = CreateFrame("Frame", nil, self.frame)
    sec:SetSize(SEC_W, 60)
    sec.title = title
    sec.cursor = 0

    local bg = sec:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetAllPoints()
    bg:SetColorTexture(0.045, 0.05, 0.065, 0.92)
    local function Edge(p1, p2)
        local t = sec:CreateTexture(nil, "BACKGROUND", nil, -6)
        t:SetColorTexture(0.30, 0.32, 0.38, 0.9)
        t:SetPoint(p1)
        t:SetPoint(p2)
        return t
    end
    Edge("TOPLEFT", "TOPRIGHT"):SetHeight(JugoUI.Px(1))
    Edge("BOTTOMLEFT", "BOTTOMRIGHT"):SetHeight(JugoUI.Px(1))
    Edge("TOPLEFT", "BOTTOMLEFT"):SetWidth(JugoUI.Px(1))
    Edge("TOPRIGHT", "BOTTOMRIGHT"):SetWidth(JugoUI.Px(1))

    local label = sec:CreateFontString(nil, "OVERLAY")
    label:SetFont(FONT, 13, "")
    label:SetPoint("TOP", 0, -9)
    label:SetText(title)
    Config:OnTheme(function()
        local tr, tg, tb = Theme()
        label:SetTextColor(math.min(1, tr * 0.6 + 0.4), math.min(1, tg * 0.6 + 0.4), math.min(1, tb * 0.6 + 0.4), 1)
        if sec.arrow then sec.arrow:SetTextColor(tr, tg, tb, 0.6) end
    end)()

    local rule = sec:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("TOPLEFT", 1, -29)
    rule:SetPoint("TOPRIGHT", -1, -29)
    rule:SetHeight(JugoUI.Px(1))
    rule:SetColorTexture(1, 1, 1, 0.06)

    local content = CreateFrame("Frame", nil, sec)
    content:SetPoint("TOPLEFT", sec, "TOPLEFT", 0, -HEAD_H)
    content:SetSize(SEC_W, 1)
    sec.content = content

    if self.accordion and title ~= "" then
        local arrow = sec:CreateFontString(nil, "OVERLAY")
        arrow:SetFont(FONT, 15, "")
        arrow:SetPoint("TOPRIGHT", -12, -8)
        arrow:SetTextColor(r, g, b, 0.6)
        arrow:SetText("-")
        sec.arrow = arrow

        local button = CreateFrame("Button", nil, sec)
        button:SetPoint("TOPLEFT", 0, 0)
        button:SetPoint("TOPRIGHT", 0, 0)
        button:SetHeight(COLLAPSED_H)
        button:SetScript("OnClick", function()
            sec.collapsed = not sec.collapsed
            self:Relayout()
        end)
        button:SetScript("OnEnter", function() bg:SetColorTexture(0.07, 0.078, 0.10, 0.95) end)
        button:SetScript("OnLeave", function() bg:SetColorTexture(0.045, 0.05, 0.065, 0.92) end)
    end

    self.sections[#self.sections + 1] = sec
    self.open = sec
    return sec
end

-- A row of the given height in the open section (a section is opened if none is).
function Panel:Row(height, background)
    local sec = self.open or self:Header("")
    local row = CreateFrame("Frame", nil, sec.content)
    row:SetSize(ROW_W, height)
    row:SetPoint("TOPLEFT", ROW_X, -sec.cursor)
    row.section = sec
    row.top = sec.cursor
    sec.cursor = sec.cursor + height
    self.lastButtons = nil

    if background ~= false then
        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.085, 0.088, 0.10, 0.92)
        row.bg = bg
        local divider = row:CreateTexture(nil, "ARTWORK")
        divider:SetPoint("BOTTOMLEFT", 12, 0)
        divider:SetPoint("BOTTOMRIGHT", -2, 0)
        divider:SetHeight(JugoUI.Px(1))
        divider:SetColorTexture(1, 1, 1, 0.05)
    end
    return row
end

-- Enter a labelled row into the search index.
function Panel:Register(row, label, desc, setting)
    local sec = row.section
    local title = sec and sec.title or ""
    row.label = label
    local entry = {
        cat = self.id, panel = self, row = row, section = sec,
        sectionTitle = title, label = label, desc = desc or "",
        haystack = (label .. " " .. (desc or "") .. " " .. title):lower(),
        setting = setting,     -- { section, key, default } of the value behind the row
    }
    Config.index[#Config.index + 1] = entry
    return entry
end

-- ---- text -------------------------------------------------------------------------------------------------------------------
-- Loose, word-wrapped description text; measured, so nothing below it overlaps.
function Panel:Desc(text)
    local sec = self.open or self:Header("")
    text = T(text)
    local fs = sec.content:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, 10, "")
    fs:SetPoint("TOPLEFT", ROW_X + 12, -sec.cursor)
    fs:SetWidth(ROW_W - 24)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    fs:SetTextColor(0.74, 0.76, 0.82, 1)
    fs:SetText(text)
    local height = math.max(12, math.ceil(fs:GetStringHeight() or 12))
    sec.cursor = sec.cursor + height + 8
    self.lastButtons = nil
    return fs
end

function Panel:Space(pixels)
    local sec = self.open or self:Header("")
    sec.cursor = sec.cursor + pixels
    self.lastButtons = nil
end

-- ============================================================================
-- Toggle
-- ============================================================================
local function CircleTexture(parent, layer, size, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetSize(size, size)
    t:SetTexture(WHITE)
    t:SetVertexColor(r, g, b, a or 1)
    pcall(t.SetMask, t, CIRCLE)
    return t
end

-- iOS switch: pill track with round caps and a sliding round knob.
local function MakeSwitch(parent, state, onChange)
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(42, 22)

    local capL = CircleTexture(t, "BACKGROUND", 22, 1, 1, 1, 1)
    capL:SetPoint("LEFT", 0, 0)
    local capR = CircleTexture(t, "BACKGROUND", 22, 1, 1, 1, 1)
    capR:SetPoint("RIGHT", 0, 0)
    local mid = t:CreateTexture(nil, "BACKGROUND")
    mid:SetPoint("TOPLEFT", 11, 0)
    mid:SetPoint("BOTTOMRIGHT", -11, 0)
    mid:SetTexture(WHITE)
    local knobShadow = CircleTexture(t, "ARTWORK", 20, 0, 0, 0, 0.35)
    local knob = CircleTexture(t, "OVERLAY", 17, 1, 1, 1, 1)

    local function Paint()
        local r, g, b = Theme()
        if t.state then
            capL:SetVertexColor(r, g, b, 1)
            capR:SetVertexColor(r, g, b, 1)
            mid:SetVertexColor(r, g, b, 1)
            knob:ClearAllPoints()
            knob:SetPoint("RIGHT", -3, 0)
            knobShadow:ClearAllPoints()
            knobShadow:SetPoint("RIGHT", -2, -1)
        else
            capL:SetVertexColor(0.28, 0.29, 0.33, 1)
            capR:SetVertexColor(0.28, 0.29, 0.33, 1)
            mid:SetVertexColor(0.28, 0.29, 0.33, 1)
            knob:ClearAllPoints()
            knob:SetPoint("LEFT", 3, 0)
            knobShadow:ClearAllPoints()
            knobShadow:SetPoint("LEFT", 4, -1)
        end
    end

    t.state = state and true or false
    Config:OnTheme(Paint)
    Paint()
    function t:Set(value)
        t.state = value and true or false
        Paint()
    end
    function t:Toggle()
        t.state = not t.state
        Paint()
        if onChange then onChange(t.state) end
    end
    t:SetScript("OnClick", function() t:Toggle() end)
    return t
end

function Panel:Toggle(label, section, key, default, desc, callback)
    label, desc = T(label), T(desc)
    local row = self:Row(desc and 44 or 36)

    local text = row:CreateFontString(nil, "OVERLAY")
    text:SetFont(FONT, 13, "")
    text:SetPoint("TOPLEFT", 12, desc and -8 or -11)
    text:SetText(label)
    text:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1)

    if desc then
        local sub = row:CreateFontString(nil, "OVERLAY")
        sub:SetFont(FONT, 10, "")
        sub:SetPoint("TOPLEFT", 12, -24)
        sub:SetWidth(ROW_W - 80)
        sub:SetJustifyH("LEFT")
        sub:SetMaxLines(1)
        sub:SetTextColor(0.66, 0.68, 0.74, 1)
        sub:SetText(desc)
    end

    local switch = MakeSwitch(row, Get(section, key, default), function(state)
        Set(section, key, state)
        if key == "enabled" then Config.SyncSection(section) end   -- module switches take effect now
        if callback then callback(state, section, key) end
    end)
    switch:SetPoint("RIGHT", -12, 0)
    row.switch = switch

    -- the whole row is the hit area
    row:EnableMouse(true)
    row:SetScript("OnMouseUp", function() switch:Toggle() end)
    row:SetScript("OnEnter", function() row.bg:SetColorTexture(0.11, 0.115, 0.13, 0.95) end)
    row:SetScript("OnLeave", function() row.bg:SetColorTexture(0.085, 0.088, 0.10, 0.92) end)

    self:Register(row, label, desc, { section, key, default })
    return row
end

-- ============================================================================
-- Slider
-- ============================================================================
local function FormatNumber(value, step)
    if step >= 1 then return string.format("%.0f", value) end
    local s = string.format("%.2f", value)
    return (s:gsub("0+$", ""):gsub("%.$", ""))
end

function Panel:Slider(label, section, key, minValue, maxValue, step, default, callback)
    label = T(label)
    local r, g, b = Theme()
    local row = self:Row(50)

    local name = row:CreateFontString(nil, "OVERLAY")
    name:SetFont(FONT, 13, "")
    name:SetPoint("TOPLEFT", 12, -8)
    name:SetText(label)
    name:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1)

    local value = Get(section, key, default)
    local valueText = row:CreateFontString(nil, "OVERLAY")
    valueText:SetFont(FONT, 13, "")
    valueText:SetPoint("TOPRIGHT", -12, -8)
    valueText:SetText(FormatNumber(value, step))
    valueText:SetTextColor(r, g, b, 1)

    local container = CreateFrame("Frame", nil, row)
    container:SetHeight(14)
    container:SetPoint("BOTTOMLEFT", 12, 6)
    container:SetPoint("BOTTOMRIGHT", -12, 6)

    local track = container:CreateTexture(nil, "BACKGROUND")
    track:SetHeight(4)
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)
    track:SetColorTexture(0.22, 0.23, 0.27, 1)

    local fill = container:CreateTexture(nil, "ARTWORK")
    fill:SetHeight(4)
    fill:SetPoint("LEFT", 0, 0)
    fill:SetColorTexture(r, g, b, 1)

    local slider = CreateFrame("Slider", nil, container)
    slider:SetAllPoints()
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(14, 14)
    thumb:SetTexture(WHITE)
    pcall(thumb.SetMask, thumb, CIRCLE)
    slider:SetThumbTexture(thumb)
    slider:SetValue(value)

    local function UpdateFill()
        local fraction = (slider:GetValue() - minValue) / math.max(1e-6, maxValue - minValue)
        fill:SetWidth(math.max(1, (container:GetWidth() or ROW_W - 24) * fraction))
    end
    Config:OnTheme(function()
        local tr, tg, tb = Theme()
        valueText:SetTextColor(tr, tg, tb, 1)
        fill:SetColorTexture(tr, tg, tb, 1)
    end)
    container:SetScript("OnSizeChanged", UpdateFill)
    UpdateFill()

    slider:SetScript("OnValueChanged", function(_, raw)
        local v = math.floor(raw / step + 0.5) * step
        if step < 1 then v = tonumber(string.format("%.2f", v)) end   -- 0.30000000000000004 -> 0.3
        valueText:SetText(FormatNumber(v, step))
        Set(section, key, v)
        UpdateFill()
        if callback then callback(v, section, key) end
    end)

    row.slider, row.valueText = slider, valueText
    self:Register(row, label, nil, { section, key, default })
    return row
end

-- ============================================================================
-- Segmented control
-- ============================================================================
-- options = { { value = "2d", label = "2D" }, ... }
function Panel:Segmented(label, section, key, options, default, callback)
    label = T(label)
    local r, g, b = Theme()
    local row = self:Row(44)

    local name = row:CreateFontString(nil, "OVERLAY")
    name:SetFont(FONT, 13, "")
    name:SetPoint("TOPLEFT", 12, -8)
    name:SetText(label)
    name:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1)

    local bar = CreateFrame("Frame", nil, row)
    bar:SetHeight(20)
    bar:SetPoint("BOTTOMLEFT", 12, 6)
    bar:SetPoint("BOTTOMRIGHT", -12, 6)
    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(0.16, 0.17, 0.20, 1)

    local count = #options
    local segments = {}
    local function Paint()
        local current = Get(section, key, default)
        local sr, sg, sb = Theme()
        for _, seg in ipairs(segments) do
            local active = seg.value == current
            seg.fill:SetColorTexture(sr, sg, sb, active and 0.9 or 0)
            seg.text:SetTextColor(active and 0.05 or 0.8, active and 0.05 or 0.82, active and 0.07 or 0.88, 1)
        end
    end

    for i, option in ipairs(options) do
        local seg = CreateFrame("Button", nil, bar)
        seg:SetPoint("TOPLEFT", bar, "TOPLEFT", (i - 1) / count * (ROW_W - 24), 0)
        seg:SetSize((ROW_W - 24) / count, 20)
        seg.fill = seg:CreateTexture(nil, "ARTWORK")
        seg.fill:SetAllPoints()
        seg.fill:SetColorTexture(r, g, b, 0)
        if i > 1 then
            local divider = seg:CreateTexture(nil, "OVERLAY")
            divider:SetPoint("LEFT", 0, 0)
            divider:SetSize(1, 20)
            divider:SetColorTexture(0, 0, 0, 0.4)
        end
        seg.text = seg:CreateFontString(nil, "OVERLAY")
        seg.text:SetFont(FONT, 11, "")
        seg.text:SetPoint("CENTER")
        seg.text:SetText(T(option.label))
        seg.value = option.value
        seg:SetScript("OnClick", function()
            Set(section, key, option.value)
            Paint()
            if callback then callback(option.value, section, key) end
        end)
        segments[i] = seg
    end
    Config:OnTheme(Paint)
    Paint()

    row.segments = segments
    self:Register(row, label, nil, { section, key, default })
    return row
end

-- ============================================================================
-- Dropdown: label left, current value + chevron right, a menu under the row
-- ============================================================================
function Panel:Dropdown(label, section, key, options, default, callback)
    label = T(label)
    local r, g, b = Theme()
    local row = self:Row(36)
    row:EnableMouse(true)

    local name = row:CreateFontString(nil, "OVERLAY")
    name:SetFont(FONT, 13, "")
    name:SetPoint("LEFT", 12, 0)
    name:SetText(label)
    name:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1)

    local arrow = row:CreateFontString(nil, "OVERLAY")
    arrow:SetFont(FONT, D.font.tiny, "")
    arrow:SetPoint("RIGHT", -12, 0)
    arrow:SetText("\226\150\190")
    arrow:SetTextColor(0.48, 0.50, 0.56, 1)

    local selected = row:CreateFontString(nil, "OVERLAY")
    selected:SetFont(FONT, 13, "")
    selected:SetPoint("RIGHT", arrow, "LEFT", -7, 0)
    -- an option is a plain string (stored as shown) or { value = ..., label = ... } (the label is
    -- translated, the value is what the profile keeps)
    local function Entry(option)
        if type(option) == "table" then return option.value, T(option.label or tostring(option.value)) end
        return option, option
    end
    local function LabelOf(value)
        for _, o in ipairs(options) do
            local v, l = Entry(o)
            if v == value then return l end
        end
        return tostring(value)
    end
    selected:SetText(LabelOf(Get(section, key, default)))
    selected:SetTextColor(r, g, b, 1)
    Config:OnTheme(function() selected:SetTextColor(Theme()) end)

    local menu = CreateFrame("Frame", nil, row, "BackdropTemplate")
    menu:SetPoint("TOPRIGHT", row, "BOTTOMRIGHT", -8, -2)
    menu:SetWidth(190)
    menu:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    menu:SetBackdropColor(DC.card[1], DC.card[2], DC.card[3], 0.99)
    menu:SetBackdropBorderColor(1, 1, 1, 0.12)
    menu:SetFrameStrata("TOOLTIP")
    menu:Hide()

    for i, option in ipairs(options) do
        local item = CreateFrame("Button", nil, menu)
        item:SetSize(186, 24)
        item:SetPoint("TOPLEFT", 2, -(i - 1) * 24 - 2)
        local hover = item:CreateTexture(nil, "BACKGROUND")
        hover:SetAllPoints()
        hover:SetColorTexture(r, g, b, 0.18)
        hover:Hide()
        local text = item:CreateFontString(nil, "OVERLAY")
        text:SetFont(FONT, D.font.small, "")
        text:SetPoint("LEFT", 10, 0)
        local optionValue, optionLabel = Entry(option)
        text:SetText(optionLabel)
        text:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1)
        item:SetScript("OnEnter", function() hover:Show() text:SetTextColor(DC.text[1], DC.text[2], DC.text[3], 1) end)
        item:SetScript("OnLeave", function() hover:Hide() text:SetTextColor(DC.textDim[1], DC.textDim[2], DC.textDim[3], 1) end)
        item:SetScript("OnClick", function()
            Set(section, key, optionValue)
            selected:SetText(optionLabel)
            menu:Hide()
            if callback then callback(optionValue, section, key) end
        end)
    end
    menu:SetHeight(#options * 24 + 4)

    row:SetScript("OnMouseDown", function() menu:SetShown(not menu:IsShown()) end)
    -- the menu closes when the mouse leaves row and menu
    menu:SetScript("OnUpdate", function(self)
        if not self:IsMouseOver(8, -8, -8, 8) and not row:IsMouseOver() then self:Hide() end
    end)

    row.menu = menu
    self:Register(row, label, nil, { section, key, default })
    return row
end

-- ============================================================================
-- Buttons: coloured by purpose, several per row when they fit
-- ============================================================================
local BUTTON_COLORS = {
    green  = { 0.13, 0.62, 0.30 },
    orange = { 0.85, 0.50, 0.12 },
    red    = { 0.78, 0.22, 0.22 },
}

local function ButtonColor(label)
    local l = label:lower()
    -- (ASCII fragments only: lower() must not depend on the locale for umlauts)
    if l:find("reset") or l:find("ksetzen") or l:find("leeren") or l:find("schen") then return BUTTON_COLORS.red end
    if l:find("unlock") or l:find("entsperren") or l:find("test") or l:find("apply") or l:find("anwenden")
       or l:find("aktualisieren") or l:find("keybind") or l:find("tastenbelegung") then return BUTTON_COLORS.green end
    if l:find("lock") or l:find("sperren") or l:find("fixieren") then return BUTTON_COLORS.orange end
    local r, g, b = Theme()
    return { r * 0.75, g * 0.75, b * 0.75 }
end

-- Width of a text at the button font; one hidden FontString does the measuring.
local measurer
local function TextWidth(text, size)
    measurer = measurer or UIParent:CreateFontString(nil, "OVERLAY")
    measurer:SetFont(FONT, size, "")
    measurer:SetText(text)
    return measurer:GetStringWidth() or 100
end

function Panel:Button(label, onClick)
    label = T(label)
    local width = math.max(150, TextWidth(label, 11) + 40)

    -- next to the previous button when there is room, else a new row
    local last = self.lastButtons
    local row, x
    if last and last.x + width + 8 <= ROW_W - 12 then
        row, x = last.row, last.x + 8
    else
        row = self:Row(34, false)
        x = 12
    end
    self.lastButtons = { row = row, x = x + width }

    local button = CreateFrame("Button", nil, row, "BackdropTemplate")
    button:SetSize(width, 28)
    button:SetPoint("TOPLEFT", x, -3)
    button:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })

    local text = button:CreateFontString(nil, "OVERLAY")
    text:SetFont(FONT, 12, "")
    text:SetPoint("CENTER", 0, 0)
    text:SetText(label)
    text:SetTextColor(1, 1, 1)

    local color = ButtonColor(label)
    local function Paint(hover)
        local m = hover and 1.25 or 1
        button:SetBackdropColor(math.min(1, color[1] * m), math.min(1, color[2] * m), math.min(1, color[3] * m), 1)
        button:SetBackdropBorderColor(0, 0, 0, 0.9)
    end
    Paint(false)
    button:SetScript("OnEnter", function() Paint(true) end)
    button:SetScript("OnLeave", function() Paint(false) end)
    button:SetScript("OnMouseDown", function() text:SetPoint("CENTER", 0, -1) end)
    button:SetScript("OnMouseUp", function() text:SetPoint("CENTER", 0, 0) end)
    button:SetScript("OnClick", function() if onClick then onClick() end end)

    row.label = row.label or label
    self:Register(row, label)
    return button
end

-- ============================================================================
-- Module cards: a two-column grid; the whole card is the switch
-- ============================================================================
function Panel:Cards(list)
    local cardW = math.floor((ROW_W - 14) / 2)
    local rows = math.ceil(#list / 2)
    local row = self:Row(rows * 56 + 8, false)

    for index, m in ipairs(list) do
        local icon, label, desc, section, key = m[1], T(m[2]), T(m[3]), m[4], m[5]
        local col, line = (index - 1) % 2, math.floor((index - 1) / 2)

        local card = CreateFrame("Button", nil, row, "BackdropTemplate")
        card:SetSize(cardW, 50)
        card:SetPoint("TOPLEFT", col * (cardW + 10), -line * 56)
        card:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })

        local tex = card:CreateTexture(nil, "ARTWORK")
        tex:SetSize(26, 26)
        tex:SetPoint("LEFT", 12, 0)
        tex:SetTexture(icon)

        local name = card:CreateFontString(nil, "OVERLAY")
        name:SetFont(FONT, 13, "")
        name:SetPoint("TOPLEFT", 50, -9)
        name:SetText(label)

        local sub = card:CreateFontString(nil, "OVERLAY")
        sub:SetFont(FONT, 10, "")
        sub:SetPoint("TOPLEFT", 50, -25)
        sub:SetWidth(cardW - 95)
        sub:SetJustifyH("LEFT")
        sub:SetMaxLines(2)
        sub:SetText(desc or "")
        sub:SetTextColor(0.66, 0.68, 0.74)

        local state = card:CreateFontString(nil, "OVERLAY")
        state:SetFont(FONT, 11, "")
        state:SetPoint("RIGHT", -9, 0)

        local function Paint()
            local r, g, b = Theme()
            if Get(section, key, true) then
                card:SetBackdropColor(r * 0.13, g * 0.13, b * 0.13, 1)
                card:SetBackdropBorderColor(r, g, b, 0.85)
                state:SetText("AN")
                state:SetTextColor(r, g, b)
                name:SetTextColor(1, 1, 1)
                tex:SetVertexColor(r, g, b, 1)
            else
                card:SetBackdropColor(0.07, 0.072, 0.085, 1)
                card:SetBackdropBorderColor(0, 0, 0, 0.9)
                state:SetText("AUS")
                state:SetTextColor(0.62, 0.63, 0.68)
                name:SetTextColor(0.78, 0.80, 0.85)
                tex:SetVertexColor(0.42, 0.44, 0.50, 0.9)
            end
        end
        Config:OnTheme(Paint)
        Paint()

        card:SetScript("OnClick", function()
            Set(section, key, not Get(section, key, true))
            if key == "enabled" and not Config.SyncSection(section) then
                JugoUI.Util.Print("Dieses Modul übernimmt die Änderung erst nach /reload.")
            end
            Paint()
        end)
        card:SetScript("OnEnter", function()
            local r, g, b = Theme()
            card:SetBackdropBorderColor(r, g, b, 1)
        end)
        card:SetScript("OnLeave", Paint)

        card.label = label
        Config.index[#Config.index + 1] = {
            cat = self.id, panel = self, row = row, section = row.section,
            sectionTitle = row.section.title, label = label, desc = desc or "",
            haystack = (label .. " " .. (desc or "") .. " " .. row.section.title):lower(),
        }
    end
    return row
end

-- ============================================================================
-- Custom row: the builder fills a plain frame of the given height
-- ============================================================================
function Panel:Custom(height, build, label)
    local row = self:Row(height, false)
    if build then build(row, ROW_W) end
    if label then self:Register(row, T(label)) end
    return row
end

-- ============================================================================
-- Jumping to a setting (search results)
-- ============================================================================
function Config:Reveal(entry)
    self:ShowCategory(entry.cat)
    local panel = entry.panel
    local sec = entry.section
    if sec and sec.collapsed then
        sec.collapsed = false
        panel:Relayout()
    end
    local scroll = self.scrollFrame
    if scroll and sec and sec.top then
        local offset = sec.top + HEAD_H + (entry.row.top or 0) - 60
        scroll:SetVerticalScroll(math.max(0, math.min(offset, scroll:GetVerticalScrollRange() or offset)))
    end

    -- flash the row in the accent colour
    local row = entry.row
    local r, g, b = Theme()
    if not row.flash then
        row.flash = row:CreateTexture(nil, "OVERLAY")
        row.flash:SetAllPoints()
        local group = row.flash:CreateAnimationGroup()
        local fade = group:CreateAnimation("Alpha")
        fade:SetFromAlpha(0.45)
        fade:SetToAlpha(0)
        fade:SetDuration(1.4)
        group:SetScript("OnFinished", function() row.flash:SetAlpha(0) end)
        row.flashGroup = group
    end
    row.flash:SetColorTexture(r, g, b, 1)
    row.flash:SetAlpha(0.45)
    row.flashGroup:Stop()
    row.flashGroup:Play()
end
