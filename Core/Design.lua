-- JugoUI Design System  ·  "Premium Glossy Dark"
-- Layered surfaces with vertical gradients, soft drop shadows, a glass sheen
-- on top edges, and a green accent glow. Shared by Config and all modules so
-- the whole UI has consistent depth.

local ADDON_NAME, JugoUI = ...

local Design = {}
JugoUI.Design = Design

local WHITE = "Interface\\Buttons\\WHITE8X8"
Design.WHITE = WHITE

local function tex(name, fallback)
    local t = JugoUI.Media and JugoUI.Media.textures
    return (t and t[name]) or fallback or WHITE
end

-- ============================================================
-- Tokens
-- ============================================================

-- Flat reference colours (used where a single colour is needed).
Design.colors = {
    bg         = { 0.050, 0.054, 0.060, 0.98 },
    panel      = { 0.090, 0.096, 0.105, 1 },
    card       = { 0.120, 0.128, 0.140, 1 },
    input      = { 0.150, 0.158, 0.172, 1 },
    inputHover = { 0.190, 0.200, 0.216, 1 },
    line       = { 1, 1, 1, 0.07 },
    border     = { 1, 1, 1, 0.10 },
    text       = { 0.94, 0.95, 0.96, 1 },
    textDim    = { 0.66, 0.68, 0.72, 1 },
    textMute   = { 0.45, 0.47, 0.52, 1 },
    danger     = { 0.95, 0.40, 0.40, 1 },
    success    = { 0.40, 0.85, 0.52, 1 },
    warning    = { 0.97, 0.74, 0.30, 1 },
}

-- Gradient pairs {topRGBA, bottomRGBA} for glossy surfaces.
Design.grad = {
    window = { { 0.075, 0.080, 0.090, 0.98 }, { 0.040, 0.043, 0.050, 0.98 } },
    panel  = { { 0.115, 0.122, 0.135, 1 },    { 0.070, 0.075, 0.085, 1 } },
    card   = { { 0.150, 0.160, 0.175, 1 },    { 0.095, 0.100, 0.112, 1 } },
    input  = { { 0.165, 0.174, 0.190, 1 },    { 0.120, 0.126, 0.140, 1 } },
}

Design.font = {
    normal = "Fonts\\FRIZQT__.TTF",
    title = 18, header = 12, body = 12, small = 11, tiny = 10,
}

Design.metrics = { pad = 16, gap = 10, rowH = 30 }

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
-- Depth primitives
-- ============================================================

-- Soft drop shadow behind a frame.
function Design.Shadow(frame, size, alpha)
    size = size or 10
    local s = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    s:SetPoint("TOPLEFT", -size, size)
    s:SetPoint("BOTTOMRIGHT", size, -size)
    s:SetTexture(tex("hqShadow", tex("shadow", "Interface\\Buttons\\WHITE8X8")))
    s:SetVertexColor(0, 0, 0, alpha or 0.55)
    frame._shadow = s
    return s
end

-- Accent (or custom) glow behind a frame; additive for a real "glow".
function Design.Glow(frame, size, r, g, b, a)
    if r == nil then r, g, b = Design.Accent() end
    local gl = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    gl:SetPoint("TOPLEFT", -(size or 8), (size or 8))
    gl:SetPoint("BOTTOMRIGHT", (size or 8), -(size or 8))
    gl:SetTexture(tex("hqGlow", tex("glow", "Interface\\Buttons\\WHITE8X8")))
    gl:SetBlendMode("ADD")
    gl:SetVertexColor(r, g, b, a or 0.35)
    frame._glow = gl
    return gl
end

-- Glass sheen: a soft white highlight along the top edge.
function Design.Sheen(frame, height)
    local sh = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    sh:SetPoint("TOPLEFT", 1, -1)
    sh:SetPoint("TOPRIGHT", -1, -1)
    sh:SetHeight(height or 10)
    sh:SetTexture(WHITE)
    JugoUI.Util.SetGradient(sh, "VERTICAL", 1, 1, 1, 0.07, 1, 1, 1, 0)
    return sh
end

-- Fill a backdrop frame with a vertical gradient (glossy body).
-- gradKey indexes Design.grad. Adds a 1px border + sheen.
function Design.Gloss(frame, gradKey, sheen)
    local g = Design.grad[gradKey] or Design.grad.panel
    local top, bot = g[1], g[2]
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    frame:SetBackdropColor(rgba(bot))
    frame:SetBackdropBorderColor(1, 1, 1, 0.09)
    local grad = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    grad:SetPoint("TOPLEFT", 1, -1)
    grad:SetPoint("BOTTOMRIGHT", -1, 1)
    grad:SetTexture(WHITE)
    JugoUI.Util.SetGradient(grad, "VERTICAL", top[1], top[2], top[3], top[4] or 1, 0, 0, 0, 0)
    frame._grad = grad
    if sheen ~= false then Design.Sheen(frame) end
    return frame
end

-- ============================================================
-- Components
-- ============================================================

-- Premium card: glossy body + soft shadow + sheen + subtle border.
-- level: "panel" (big surface) or "card" (raised tile, default).
function Design.Card(parent, level)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Design.Shadow(f, 9, 0.50)
    Design.Gloss(f, level or "card", true)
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
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", insetL or 0, yOffset)
    line:SetPoint("TOPRIGHT", -(insetR or 0), yOffset)
    line:SetColorTexture(rgba(c or Design.colors.line))
    return line
end

-- Glossy button. variant: "default" | "accent" | "danger".
function Design.Button(parent, width, height, label, variant, onClick)
    variant = variant or "default"
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 120, height or 28)
    Design.Gloss(btn, variant == "default" and "card" or "input", true)
    local glow = Design.Glow(btn, 6, nil, nil, nil, 0)  -- hidden until hover (accent)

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
            btn:SetBackdropBorderColor(1, 1, 1, hover and 0.18 or 0.10)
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

-- Glossy sliding toggle with a glowing knob when on.
function Design.Toggle(parent, initial, onChange)
    local W, H = 36, 18
    local t = CreateFrame("Button", nil, parent, "BackdropTemplate")
    t:SetSize(W, H)
    Design.Gloss(t, "input", false)
    local glow = Design.Glow(t, 5, nil, nil, nil, 0)

    local knob = t:CreateTexture(nil, "OVERLAY")
    knob:SetSize(H - 6, H - 6)

    t.state = initial and true or false

    local function paint()
        local r, g, b = Design.Accent()
        if t.state then
            t:SetBackdropColor(r * 0.30, g * 0.30, b * 0.30, 1)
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
