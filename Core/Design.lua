-- JugoUI Design System  ·  "Flat Dark Minimal"
-- Matte surfaces without gradients, 1px hairline borders, no glow or sheen. One
-- accent colour (the theme colour) marks what is active. Shared by Config and
-- every module that wants the same look.

local ADDON_NAME, JugoUI = ...

local Design = {}
JugoUI.Design = Design

local WHITE = "Interface/Buttons/WHITE8X8"
Design.WHITE = WHITE

local function tex(name, fallback)
    local t = JugoUI.Media and JugoUI.Media.textures
    return (t and t[name]) or fallback or WHITE
end

-- ============================================================
-- Tokens
-- ============================================================

-- Surfaces step up in brightness: bg < panel < card < input.
Design.colors = {
    bg         = { 0.055, 0.058, 0.066, 0.97 },
    panel      = { 0.075, 0.079, 0.088, 1 },
    card       = { 0.102, 0.107, 0.118, 1 },
    input      = { 0.130, 0.136, 0.150, 1 },
    inputHover = { 0.170, 0.178, 0.195, 1 },
    line       = { 1, 1, 1, 0.06 },
    border     = { 1, 1, 1, 0.08 },
    text       = { 0.93, 0.94, 0.96, 1 },
    textDim    = { 0.62, 0.64, 0.69, 1 },
    textMute   = { 0.50, 0.52, 0.58, 1 },   -- >= 4.5:1 on the panel colours
    danger     = { 0.93, 0.38, 0.38, 1 },
    success    = { 0.40, 0.85, 0.52, 1 },
    warning    = { 0.97, 0.74, 0.30, 1 },
}

-- Flat fills per surface level (both stops equal: no gradient any more).
Design.grad = {
    window = { { 0.055, 0.058, 0.066, 0.97 }, { 0.055, 0.058, 0.066, 0.97 } },
    panel  = { { 0.075, 0.079, 0.088, 1 },    { 0.075, 0.079, 0.088, 1 } },
    card   = { { 0.102, 0.107, 0.118, 1 },    { 0.102, 0.107, 0.118, 1 } },
    input  = { { 0.130, 0.136, 0.150, 1 },    { 0.130, 0.136, 0.150, 1 } },
}

-- Arial Narrow is crisp at small sizes and has Latin + Cyrillic; the CJK clients
-- have to keep the font Blizzard picked for them.
local function PickFont()
    local locale = GetLocale and GetLocale() or "enUS"
    if locale == "koKR" or locale == "zhCN" or locale == "zhTW" then
        return rawget(_G, "STANDARD_TEXT_FONT") or "Fonts/FRIZQT__.TTF"
    end
    return "Fonts/ARIALN.TTF"
end

Design.font = {
    normal = PickFont(),
    title = 19, header = 14, body = 13, small = 12, tiny = 11,
}

Design.metrics = { pad = 16, gap = 10, rowH = 30 }

-- Shared frame surfaces live in Utilities (they are needed before this file loads).
Design.surface = JugoUI.Util.Surface

local function rgba(c, a) return c[1], c[2], c[3], a or c[4] or 1 end
Design.rgba = rgba

function Design.Accent(a)
    local r, g, b = JugoUI.Util.GetThemeColor()
    return r, g, b, a or 1
end

function Design.AccentHex()
    local r, g, b = JugoUI.Util.GetThemeColor()
    return string.format("ff%02x%02x%02x", r * 255, g * 255, b * 255)
end

-- ============================================================
-- Surface primitives (flat)
-- ============================================================

-- A shadow is only worth it on a floating window: very soft, low alpha.
function Design.Shadow(frame, size, alpha)
    size = size or 10
    local s = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    s:SetPoint("TOPLEFT", -size, size)
    s:SetPoint("BOTTOMRIGHT", size, -size)
    s:SetTexture(tex("hqShadow", tex("shadow", WHITE)))
    s:SetVertexColor(0, 0, 0, math.min(alpha or 0.4, 0.4))
    frame._shadow = s
    return s
end

-- Kept for callers that still ask for a glow: an invisible texture that accepts
-- SetVertexColor, so hover code written for the old look keeps working.
function Design.Glow(frame, size)
    local gl = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    gl:SetPoint("TOPLEFT", -(size or 8), (size or 8))
    gl:SetPoint("BOTTOMRIGHT", (size or 8), -(size or 8))
    gl:SetColorTexture(0, 0, 0, 0)
    gl:Hide()
    frame._glow = gl
    return gl
end

-- No sheen in the flat style.
function Design.Sheen() end

-- Flat body + 1px hairline border. gradKey indexes Design.grad.
function Design.Gloss(frame, gradKey)
    local g = Design.grad[gradKey] or Design.grad.panel
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    frame:SetBackdropColor(rgba(g[2]))
    frame:SetBackdropBorderColor(1, 1, 1, 0.08)
    return frame
end

-- ============================================================
-- Components
-- ============================================================

-- Card: flat body with a hairline border.
-- level: "panel" (big surface) or "card" (raised tile, default).
function Design.Card(parent, level)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Design.Gloss(f, level or "card")
    return f
end

function Design.Text(parent, size, color, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(Design.font.normal, size or Design.font.body, flags or "")
    fs:SetTextColor(rgba(color or Design.colors.text))
    return fs
end

function Design.Hairline(parent, yOffset, insetL, insetR, c)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(JugoUI.Px(1))
    line:SetPoint("TOPLEFT", insetL or 0, yOffset)
    line:SetPoint("TOPRIGHT", -(insetR or 0), yOffset)
    line:SetColorTexture(rgba(c or Design.colors.line))
    return line
end

-- Flat button. variant: "default" | "accent" | "danger".
function Design.Button(parent, width, height, label, variant, onClick)
    variant = variant or "default"
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 120, height or 28)
    Design.Gloss(btn, variant == "default" and "card" or "input")
    local glow = Design.Glow(btn, 6)

    local fs = Design.Text(btn, Design.font.small)
    fs:SetPoint("CENTER")
    fs:SetText(label or "")
    btn.text = fs

    local function paint(hover)
        local C = Design.colors
        if variant == "accent" then
            local r, g, b = Design.Accent()
            btn:SetBackdropBorderColor(r, g, b, hover and 1 or 0.75)
            fs:SetTextColor(r, g, b, 1)
            glow:SetVertexColor(r, g, b, hover and 0.45 or 0)
        elseif variant == "danger" then
            local d = C.danger
            btn:SetBackdropBorderColor(d[1], d[2], d[3], hover and 1 or 0.6)
            fs:SetTextColor(d[1], d[2], d[3], 1)
            glow:SetVertexColor(d[1], d[2], d[3], hover and 0.4 or 0)
        else
            btn:SetBackdropColor(rgba(hover and C.inputHover or C.card))
            btn:SetBackdropBorderColor(1, 1, 1, hover and 0.16 or 0.08)
            fs:SetTextColor(rgba(hover and C.text or C.textDim))
            local r, g, b = Design.Accent()
            glow:SetVertexColor(r, g, b, hover and 0.18 or 0)
        end
    end
    paint(false)

    btn:SetScript("OnEnter", function() paint(true) end)
    btn:SetScript("OnLeave", function() paint(false) end)
    if onClick then btn:SetScript("OnClick", onClick) end
    btn.Refresh = paint
    return btn
end

-- Flat sliding toggle; the knob takes the accent colour when on.
function Design.Toggle(parent, initial, onChange)
    local W, H = 36, 18
    local t = CreateFrame("Button", nil, parent, "BackdropTemplate")
    t:SetSize(W, H)
    Design.Gloss(t, "input")
    local glow = Design.Glow(t, 5)

    local knob = t:CreateTexture(nil, "OVERLAY")
    knob:SetSize(H - 6, H - 6)

    t.state = initial and true or false

    local function paint()
        local r, g, b = Design.Accent()
        if t.state then
            t:SetBackdropColor(r * 0.28, g * 0.28, b * 0.28, 1)
            t:SetBackdropBorderColor(r, g, b, 0.9)
            knob:SetColorTexture(r, g, b, 1)
            knob:ClearAllPoints(); knob:SetPoint("RIGHT", -3, 0)
            glow:SetVertexColor(r, g, b, 0.40)
        else
            t:SetBackdropColor(rgba(Design.colors.input))
            t:SetBackdropBorderColor(1, 1, 1, 0.12)
            knob:SetColorTexture(0.58, 0.60, 0.64, 1)
            knob:ClearAllPoints(); knob:SetPoint("LEFT", 3, 0)
            glow:SetVertexColor(r, g, b, 0)
        end
    end
    paint()

    t:SetScript("OnClick", function(self)
        self.state = not self.state
        paint()
        if onChange then onChange(self.state) end
    end)
    t.Refresh = paint
    function t:SetState(v) self.state = v and true or false; paint() end
    return t
end

-- ============================================================
-- One-time accent migration: switch saved theme to bold green (requested).
-- ============================================================
local _accentMig = CreateFrame("Frame")
_accentMig:RegisterEvent("PLAYER_LOGIN")
_accentMig:SetScript("OnEvent", function()
    local function try()
        if JugoUI.db and JugoUI.db.profile then
            if not JugoUI.db.profile._accentGreenV1 then
                JugoUI.db.profile.theme = { r = 0, g = 0.8, b = 0.4, a = 0.8 }
                JugoUI.db.profile._accentGreenV1 = true
            end
        else
            C_Timer.After(0.5, try)
        end
    end
    try()
end)
