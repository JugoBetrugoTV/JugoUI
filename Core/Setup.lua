-- JugoUI Setup Wizard v4
-- A premium, MODAL, comprehensive first-run wizard. Darkens the whole screen,
-- has a left category list (like the real settings), scrollable content, and
-- covers ~90% of the addon: language, accent, style, every core module + key
-- sliders, combat text, raid frames, nameplates, chat, minimap, tooltip, bags,
-- PvP, PvE, QoL. Public API kept compatible: :Start(), :ShouldRun().

local ADDON_NAME, JugoUI = ...

local Setup = {}
JugoUI.Setup = Setup

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT  = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local D  = JugoUI.Design
local DC = D.colors
local function rgba(c, a) return c[1], c[2], c[3], a or c[4] or 1 end
local function Accent(a) local r,g,b = JugoUI.Util.GetThemeColor(); return r,g,b, a or 1 end
local function Sec(name) JugoUI.db.profile[name] = JugoUI.db.profile[name] or {}; return JugoUI.db.profile[name] end

-- ============================================================
-- Premium row helpers (operate on a scroll child, return next y)
-- ============================================================
local CW = 524  -- content width

local function Header(c, y, text)
    local tr, tg, tb = Accent()
    local bar = c:CreateTexture(nil, "ARTWORK")
    bar:SetPoint("TOPLEFT", 2, y); bar:SetSize(3, 16)
    bar:SetColorTexture(tr, tg, tb, 1)
    local fs = c:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, 15, "")
    fs:SetPoint("TOPLEFT", 12, y - 1)
    fs:SetText(text); fs:SetTextColor(1, 1, 1)
    return y - 26
end

local function Desc(c, y, text)
    local fs = c:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, 11, "")
    fs:SetPoint("TOPLEFT", 4, y); fs:SetWidth(CW - 8); fs:SetJustifyH("LEFT")
    fs:SetText(text); fs:SetTextColor(rgba(DC.textMute))
    return y - fs:GetStringHeight() - 10
end

local function Card(c, y, h)
    local row = CreateFrame("Frame", nil, c, "BackdropTemplate")
    row:SetPoint("TOPLEFT", 2, y); row:SetSize(CW - 4, h)
    row:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    row:SetBackdropColor(rgba(DC.card))
    row:SetBackdropBorderColor(rgba(DC.line))
    return row
end

local function Check(c, y, label, desc, get, set)
    local h = desc and 46 or 32
    local row = Card(c, y, h)
    local box = CreateFrame("Button", nil, row, "BackdropTemplate")
    box:SetSize(18, 18); box:SetPoint("LEFT", 10, 0)
    box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    box:SetBackdropColor(rgba(DC.input))
    box:SetBackdropBorderColor(0.35, 0.36, 0.4, 1)
    local mark = box:CreateTexture(nil, "OVERLAY")
    mark:SetPoint("TOPLEFT", 3, -3); mark:SetPoint("BOTTOMRIGHT", -3, 3)
    local function paint() local tr,tg,tb = Accent(); if get() then mark:SetColorTexture(tr,tg,tb,1) else mark:SetColorTexture(0,0,0,0) end end
    paint()
    local function toggle() set(not get()); paint() end
    box:SetScript("OnClick", toggle)

    local lab = row:CreateFontString(nil, "OVERLAY")
    lab:SetFont(FONT, 13, ""); lab:SetPoint("TOPLEFT", box, "TOPRIGHT", 10, desc and -1 or -3)
    lab:SetText(label); lab:SetTextColor(rgba(DC.text))
    if desc then
        local d = row:CreateFontString(nil, "OVERLAY")
        d:SetFont(FONT, 10, ""); d:SetPoint("TOPLEFT", lab, "BOTTOMLEFT", 0, -3)
        d:SetWidth(CW - 60); d:SetJustifyH("LEFT"); d:SetText(desc); d:SetTextColor(rgba(DC.textMute))
    end
    row:EnableMouse(true)
    row:SetScript("OnMouseUp", toggle)
    row:SetScript("OnEnter", function() row:SetBackdropBorderColor(Accent(0.5)) end)
    row:SetScript("OnLeave", function() row:SetBackdropBorderColor(rgba(DC.line)) end)
    return y - h - 6
end

local function Slider(c, y, label, minV, maxV, step, get, set)
    local row = Card(c, y, 44)
    local lab = row:CreateFontString(nil, "OVERLAY")
    lab:SetFont(FONT, 12, ""); lab:SetPoint("TOPLEFT", 12, -7)
    lab:SetText(label); lab:SetTextColor(rgba(DC.text))
    local val = row:CreateFontString(nil, "OVERLAY")
    val:SetFont(FONT, 12, ""); val:SetPoint("TOPRIGHT", -12, -7)
    val:SetTextColor(Accent())
    local function fmt(v) if step < 1 then return string.format("%.1f", v) else return string.format("%d", v) end end
    val:SetText(fmt(get()))

    local s = CreateFrame("Slider", nil, row)
    s:SetPoint("BOTTOMLEFT", 12, 8); s:SetPoint("BOTTOMRIGHT", -12, 8); s:SetHeight(12)
    s:SetOrientation("HORIZONTAL"); s:SetMinMaxValues(minV, maxV); s:SetValueStep(step)
    s:SetObeyStepOnDrag(true); s:SetValue(get())
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetHeight(4); track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetColorTexture(0.22, 0.23, 0.27, 1)
    local fill = s:CreateTexture(nil, "ARTWORK")
    fill:SetHeight(4); fill:SetPoint("LEFT"); fill:SetColorTexture(Accent())
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(12, 12); thumb:SetColorTexture(1, 1, 1, 1); s:SetThumbTexture(thumb)
    local function refl() local pct = (s:GetValue()-minV)/math.max(1e-6,(maxV-minV)); fill:SetWidth(math.max(1,(CW-28)*pct)) end
    refl()
    s:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v/step + 0.5)*step
        val:SetText(fmt(v)); set(v); refl()
    end)
    return y - 50
end

-- A/B (or up to 3) choice cards. opts = {{label,desc,value}}
local function Choice(c, y, opts, get, set)
    local tr, tg, tb = Accent()
    local btns = {}
    local w = math.floor((CW - 4 - (#opts-1)*8) / #opts)
    local function repaint()
        for _, b in ipairs(btns) do
            local on = get() == b.value
            b:SetBackdropColor(on and tr*0.22 or DC.card[1], on and tg*0.22 or DC.card[2], on and tb*0.22 or DC.card[3], 1)
            b:SetBackdropBorderColor(on and tr or DC.line[1], on and tg or DC.line[2], on and tb or DC.line[3], on and 1 or DC.line[4])
        end
    end
    local x = 2
    for _, o in ipairs(opts) do
        local b = CreateFrame("Button", nil, c, "BackdropTemplate")
        b:SetSize(w, 50); b:SetPoint("TOPLEFT", x, y)
        b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
        b.value = o.value
        local l = b:CreateFontString(nil, "OVERLAY"); l:SetFont(FONT, 14, ""); l:SetPoint("TOP", 0, -8); l:SetText(o.label); l:SetTextColor(1,1,1)
        local d = b:CreateFontString(nil, "OVERLAY"); d:SetFont(FONT, 10, ""); d:SetPoint("TOP", 0, -26); d:SetWidth(w-8); d:SetJustifyH("CENTER"); d:SetText(o.desc or ""); d:SetTextColor(rgba(DC.textMute))
        b:SetScript("OnClick", function() set(o.value); repaint() end)
        btns[#btns+1] = b; x = x + w + 8
    end
    repaint()
    return y - 60
end

local function Swatches(c, y)
    local cols = {
        { name = "Green", r = 0, g = 0.8, b = 0.4 },
        { name = "Class", class = true },
        { name = "Blue", r = 0.25, g = 0.6, b = 1 },
        { name = "Purple", r = 0.64, g = 0.35, b = 0.95 },
        { name = "Red", r = 0.85, g = 0.2, b = 0.25 },
        { name = "Gold", r = 0.95, g = 0.75, b = 0.2 },
    }
    local x = 2
    for _, def in ipairs(cols) do
        local r, g, b = def.r, def.g, def.b
        if def.class then local _, cls = UnitClass("player"); local cc = RAID_CLASS_COLORS[cls]; if cc then r,g,b = cc.r,cc.g,cc.b else r,g,b=1,1,1 end end
        local sw = CreateFrame("Button", nil, c, "BackdropTemplate")
        sw:SetSize(82, 40); sw:SetPoint("TOPLEFT", x, y)
        sw:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
        sw:SetBackdropColor(r*0.28, g*0.28, b*0.28, 1); sw:SetBackdropBorderColor(r, g, b, 1)
        local t = sw:CreateFontString(nil, "OVERLAY"); t:SetFont(FONT, 11, ""); t:SetPoint("CENTER"); t:SetText(def.name); t:SetTextColor(r,g,b)
        sw:SetScript("OnClick", function()
            JugoUI.db.profile.theme = { r=r, g=g, b=b, a=0.8 }
            if Setup.frame and Setup.frame.accentLine then Setup.frame.accentLine:SetColorTexture(r, g, b, 0.9) end
        end)
        x = x + 86
    end
    return y - 50
end

-- ============================================================
-- Pages  { title, build(content, y) -> nil }
-- ============================================================
local function mod(c, y, label, desc, sec, key, defOn)
    local s = Sec(sec); key = key or "enabled"
    if defOn == nil then defOn = true end
    return Check(c, y, label, desc,
        function() if defOn then return s[key] ~= false else return s[key] == true end end,
        function(v) s[key] = v end)
end
local function opt(c, y, label, desc, sec, key, defOn)  -- sub-option (default depends)
    local s = Sec(sec)
    if defOn == nil then defOn = true end
    return Check(c, y, label, desc,
        function() if defOn then return s[key] ~= false else return s[key] == true end end,
        function(v) s[key] = v end)
end

Setup.pages = {
{ title = "Welcome", build = function(c, y)
    y = Header(c, y, "Welcome to JugoUI")
    y = Desc(c, y, "This wizard configures most of the addon. Pick a category on the left or step through with Next. Everything is also under ESC > JugoUI Settings.")
    y = Header(c, y, "Language")
    local g = Sec("general")
    y = Choice(c, y, {{label="Auto",desc="Client locale",value="auto"},{label="English",value="en"},{label="Deutsch",value="de"}},
        function() return g.language or "auto" end, function(v) g.language = v end)
    y = Header(c, y, "Accent Colour")
    y = Swatches(c, y)
    y = Header(c, y, "Visual Style")
    y = Choice(c, y, {{label="Flat",desc="Matte, hairline borders (default)",value=true},{label="Classic",desc="Older bar look where available",value=false}},
        function() return g.flatStyle ~= false end, function(v) g.flatStyle = v end)
end },

{ title = "Unit Frames", build = function(c, y)
    y = Header(c, y, "Unit Frames")
    y = mod(c, y, "Enable Unit Frames", "Player / Target / Focus / Pet / Boss", "unitframes", "enabled")
    y = opt(c, y, "Heal prediction & absorbs", "Incoming heals + shields on the health bar", "unitframes", "showHealPrediction")
    y = opt(c, y, "Enemy spec icon (arena)", "Show the target's spec top-left", "unitframes", "showSpecIcon")
    y = opt(c, y, "Mouseover highlight", "Subtle highlight on hover", "unitframes", "mouseoverHighlight")
    y = opt(c, y, "Boss frames", "Show encounter boss frames", "unitframes", "showBoss")
    y = Slider(c, y, "Player width", 150, 350, 5, function() local f=Sec("unitframes").frameSize; return f and f.player and f.player.width or 240 end,
        function(v) local s=Sec("unitframes"); s.frameSize=s.frameSize or {}; s.frameSize.player=s.frameSize.player or {}; s.frameSize.player.width=v end)
end },

{ title = "Raid Frames", build = function(c, y)
    y = Header(c, y, "Raid Frames")
    y = Desc(c, y, "Blizzard's frames are very complete; JugoUI's add heal-absorb, res/summon/phase icons and Clique click-cast.")
    local rf = Sec("raidframes")
    y = Choice(c, y, {{label="Blizzard",desc="Recommended",value=false},{label="JugoUI",desc="Own frames",value=true}},
        function() return rf.enabled == true end, function(v) rf.enabled = v; rf.hideBlizzard = v end)
    y = opt(c, y, "Power bar", "Show mana/energy under health", "raidframes", "showPowerBar")
    y = opt(c, y, "Range fading", "Fade out-of-range members", "raidframes", "rangeCheck")
    y = opt(c, y, "Incoming heals", "Heal prediction overlay", "raidframes", "showIncomingHeals")
    y = opt(c, y, "Only dispellable debuffs", "Hide noise, show what you can dispel", "raidframes", "showDispellableOnly")
end },

{ title = "Action Bars", build = function(c, y)
    y = Header(c, y, "Action Bars")
    y = mod(c, y, "Enable JugoUI Bars", "5 bars + pet/stance with paging", "custombars", "enabled")
    y = opt(c, y, "Show empty slots", "Display empty button outlines", "custombars", "showEmpty")
    y = opt(c, y, "Range indicator", "Red tint when out of range", "custombars", "rangeIndicator")
    y = Slider(c, y, "Button size", 28, 56, 1, function() return Sec("custombars").size or 38 end, function(v) Sec("custombars").size = v end)
    y = Slider(c, y, "Spacing", 0, 12, 1, function() return Sec("custombars").spacing or 4 end, function(v) Sec("custombars").spacing = v end)
end },

{ title = "Cast Bars", build = function(c, y)
    y = Header(c, y, "Cast Bars")
    y = mod(c, y, "Enable Cast Bars", "Detached castbars for player/target/focus", "castbar", "enabled")
    y = opt(c, y, "Channel ticks", "Tick marks on channels (approximate)", "castbar", "castTicks")
    y = opt(c, y, "Latency zone", "Ping window at the bar end (player)", "castbar", "latencyZone")
    y = opt(c, y, "Interrupt feedback", "Flash red on interrupt", "castbar", "interruptFlash")
end },

{ title = "Buffs & Debuffs", build = function(c, y)
    y = Header(c, y, "Buffs & Debuffs (top-right)")
    y = mod(c, y, "Enable Buff/Debuff display", "Own movable buff + debuff frames", "playerBuffs", "enabled")
    y = opt(c, y, "Buff durations", "Countdown numbers on buffs", "playerBuffs", "showBuffDurations")
    y = opt(c, y, "Debuff durations", "Countdown numbers on debuffs", "playerBuffs", "showDebuffDurations")
    y = Slider(c, y, "Buff size", 20, 48, 1, function() return Sec("playerBuffs").buffSize or 32 end, function(v) Sec("playerBuffs").buffSize = v end)
    y = Slider(c, y, "Buffs per row", 6, 20, 1, function() return Sec("playerBuffs").buffsPerRow or 12 end, function(v) Sec("playerBuffs").buffsPerRow = v end)
end },

{ title = "Nameplates", build = function(c, y)
    y = Header(c, y, "Nameplates")
    y = mod(c, y, "Enable Nameplates", "Smart stacking + extra info", "nameplates", "enabled")
    y = opt(c, y, "Target arrows", "> < arrows on your target's plate", "nameplates", "targetArrows")
    y = opt(c, y, "Execute-range glow", "Red glow when enemy is low", "nameplates", "executeGlow")
    y = opt(c, y, "CC display", "Show crowd-control on plates", "nameplates", "showCC")
    y = opt(c, y, "Cast bar", "Castbar on nameplates", "nameplates", "showCastBar")
    y = opt(c, y, "Own dots only", "Only show your own DoTs", "nameplates", "ownDotsOnly")
end },

{ title = "Combat Text", build = function(c, y)
    y = Header(c, y, "Combat Text")
    y = Desc(c, y, "Outgoing damage uses Blizzard's native text (12.0.7 locks the combat log). Optionally float incoming damage/heal over your frame (TukUI-style).")
    local cf = Sec("combatfeedback")
    y = Choice(c, y, {{label="Blizzard only",desc="Native numbers",value=false},{label="+ Player feedback",desc="Incoming over your frame",value=true}},
        function() return cf.enabled ~= false end, function(v) cf.enabled = v end)
end },

{ title = "Chat", build = function(c, y)
    y = Header(c, y, "Chat")
    y = mod(c, y, "Enable Chat skin", "Tabs, icon bar, copy, timestamps", "chat", "enabled")
    y = opt(c, y, "Timestamps", "[HH:MM] before messages", "chat", "timestamps")
    y = opt(c, y, "Copy button", "Copy chat to clipboard", "chat", "copyChat")
    y = opt(c, y, "URL links", "Make links clickable", "chat", "urlLinks")
    y = opt(c, y, "Class colours", "Colour player names by class", "chat", "classColors")
end },

{ title = "Interface", build = function(c, y)
    y = Header(c, y, "Minimap")
    y = mod(c, y, "Enable Minimap skin", "Square minimap + clock", "minimap", "enabled")
    y = opt(c, y, "Show coords", "Player coordinates", "minimap", "showCoords")
    y = Header(c, y, "Tooltip")
    y = mod(c, y, "Enable Tooltip", "Class-coloured + spec/ilvl", "tooltip", "enabled")
    y = opt(c, y, "Show spec & item level", "On player tooltips", "tooltip", "showSpec")
    y = opt(c, y, "Hide in combat", "Hide tooltips while fighting", "tooltip", "hideInCombat", false)
end },

{ title = "Bags", build = function(c, y)
    y = Header(c, y, "Bags")
    y = mod(c, y, "Enable Bag skin", "Skin + item level + junk + currency", "bags", "enabled")
    y = opt(c, y, "Combined bags", "All bags in one window", "bags", "oneBag")
    y = opt(c, y, "Item level", "Show ilvl on equippables", "bags", "showItemLevel")
    y = opt(c, y, "Junk coin icon", "Mark grey items", "bags", "showJunk")
    y = opt(c, y, "Sort on open", "Auto-sort when opening", "bags", "autoSort", false)
end },

{ title = "PvP Package", build = function(c, y)
    y = Header(c, y, "PvP (secret-safe for 12.0)")
    y = mod(c, y, "DR Tracker", "Diminishing returns on arena frames", "drtracker", "enabled")
    y = mod(c, y, "Trinket Tracker", "Enemy PvP trinket cooldown", "trinkets", "enabled")
    y = mod(c, y, "Immunity Warning", "Bubble/Block & big defensives", "immunities", "enabled")
    y = mod(c, y, "Big Debuffs", "Important CC large on target/focus", "bigdebuffs", "enabled")
    local ec = Sec("enemycd")
    y = Check(c, y, "Enemy Cooldowns", "Window + nameplate CDs (BG/world)",
        function() return ec.windowEnabled ~= false end, function(v) ec.windowEnabled = v; ec.nameplateEnabled = v end)
end },

{ title = "PvE & QoL", build = function(c, y)
    y = Header(c, y, "PvE Tools")
    y = mod(c, y, "PvE helpers", "M+ timer, pull timer, boss alerts, combat-res tracker", "pve", "enabled")
    y = Header(c, y, "Quality of Life")
    local q = Sec("qol")
    y = Check(c, y, "Auto-repair", "Repair at vendors", function() return q.autoRepair ~= false end, function(v) q.autoRepair = v end)
    y = Check(c, y, "Auto-sell junk", "Sell grey items", function() return q.autoSellJunk ~= false end, function(v) q.autoSellJunk = v end)
    y = Check(c, y, "Fast loot", "Speed up looting", function() return q.fastLoot ~= false end, function(v) q.fastLoot = v end)
    y = Check(c, y, "Skip cinematics", "Auto-skip movies", function() return q.skipCinematics ~= false end, function(v) q.skipCinematics = v end)
end },

{ title = "Finish", build = function(c, y)
    y = Header(c, y, "All set!")
    y = Desc(c, y, "|cff00cc66Unlock All|r at the top of the Settings window lets you drag every element. Re-open settings with ESC > JugoUI Settings or the minimap button. Re-run this wizard from Settings > General.")
    y = Desc(c, y, "Click Finish to apply everything with a reload.")
end },
}

-- ============================================================
-- Frame
-- ============================================================
function Setup:CreateFrame()
    if self.frame then return self.frame end
    local tr, tg, tb = Accent()

    local blocker = CreateFrame("Frame", "JugoUI_SetupBlocker", UIParent)
    blocker:SetAllPoints(UIParent); blocker:SetFrameStrata("FULLSCREEN_DIALOG")
    blocker:EnableMouse(true); blocker:SetScript("OnMouseWheel", function() end)
    local dark = blocker:CreateTexture(nil, "BACKGROUND"); dark:SetAllPoints(); dark:SetColorTexture(0,0,0,0.75)
    blocker:Hide(); self.blocker = blocker

    local f = CreateFrame("Frame", "JugoUI_SetupWizard", blocker, "BackdropTemplate")
    f:SetSize(820, 560); f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetFrameLevel(blocker:GetFrameLevel() + 10)
    f:EnableMouse(true)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    f:SetBackdropColor(rgba(DC.bg)); f:SetBackdropBorderColor(tr, tg, tb, 0.85)
    if D.Shadow then D.Shadow(f, 14, 0.7) end

    local grad = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    grad:SetPoint("TOPLEFT", 1, -1); grad:SetPoint("BOTTOMRIGHT", -1, 1); grad:SetTexture(WHITE)
    local gw1, gw2 = D.grad.window[1], D.grad.window[2]
    JugoUI.Util.SetGradient(grad, "VERTICAL", gw1[1], gw1[2], gw1[3], gw1[4] or 1, gw2[1], gw2[2], gw2[3], gw2[4] or 1)

    -- Left category list
    local side = CreateFrame("Frame", nil, f)
    side:SetPoint("TOPLEFT", 1, -1); side:SetPoint("BOTTOMLEFT", 1, 1); side:SetWidth(196)
    local sideBg = side:CreateTexture(nil, "BACKGROUND", nil, 2)
    sideBg:SetAllPoints(); sideBg:SetColorTexture(rgba(DC.panel))
    local sideLine = side:CreateTexture(nil, "ARTWORK")
    sideLine:SetPoint("TOPRIGHT", 0, 0); sideLine:SetPoint("BOTTOMRIGHT", 0, 0); sideLine:SetWidth(JugoUI.Px(1)); sideLine:SetColorTexture(tr, tg, tb, 0.4)

    local logo = side:CreateFontString(nil, "OVERLAY")
    logo:SetFont(FONT, 21, ""); logo:SetPoint("TOPLEFT", 18, -18)
    logo:SetText("|cff00cc66Jugo|r|cffffffffUI|r")
    local sub = side:CreateFontString(nil, "OVERLAY")
    sub:SetFont(FONT, 10, ""); sub:SetPoint("TOPLEFT", 20, -42); sub:SetText("Setup"); sub:SetTextColor(rgba(DC.textMute))

    f.navBtns = {}
    for i, page in ipairs(self.pages) do
        local b = CreateFrame("Button", nil, side, "BackdropTemplate")
        b:SetSize(176, 26); b:SetPoint("TOPLEFT", 10, -60 - (i-1)*28)
        b:SetBackdrop({ bgFile = WHITE })
        b:SetBackdropColor(0,0,0,0)
        local hl = b:CreateTexture(nil, "BACKGROUND"); hl:SetPoint("LEFT"); hl:SetSize(3, 26); hl:SetColorTexture(tr,tg,tb,1); hl:Hide(); b.hl = hl
        local t = b:CreateFontString(nil, "OVERLAY"); t:SetFont(FONT, 12, ""); t:SetPoint("LEFT", 12, 0); t:SetText(page.title); t:SetTextColor(rgba(DC.textDim)); b.t = t
        b:SetScript("OnClick", function() Setup:GoStep(i) end)
        b:SetScript("OnEnter", function() if Setup.step ~= i then t:SetTextColor(rgba(DC.text)) end end)
        b:SetScript("OnLeave", function() if Setup.step ~= i then t:SetTextColor(rgba(DC.textDim)) end end)
        f.navBtns[i] = b
    end

    -- Right header
    local title = f:CreateFontString(nil, "OVERLAY")
    title:SetFont(FONT, 18, ""); title:SetPoint("TOPLEFT", side, "TOPRIGHT", 22, -20)
    f.pageTitle = title
    local step = f:CreateFontString(nil, "OVERLAY")
    step:SetFont(FONT, 11, ""); step:SetPoint("TOPRIGHT", -22, -24); step:SetTextColor(rgba(DC.textMute)); f.stepText = step
    local accentLine = f:CreateTexture(nil, "ARTWORK")
    accentLine:SetPoint("TOPLEFT", side, "TOPRIGHT", 22, -46); accentLine:SetPoint("TOPRIGHT", -22, -46); accentLine:SetHeight(2)
    accentLine:SetTexture(WHITE); accentLine:SetColorTexture(tr, tg, tb, 0.9); f.accentLine = accentLine

    -- Content sits in a defined dark panel (so text/cards never float on black).
    local panel = CreateFrame("Frame", nil, f, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", side, "TOPRIGHT", 16, -56)
    panel:SetPoint("BOTTOMRIGHT", -16, 54)
    panel:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
    panel:SetBackdropColor(rgba(DC.panel))
    panel:SetBackdropBorderColor(rgba(DC.line))
    local pgrad = panel:CreateTexture(nil, "BACKGROUND", nil, 1)
    pgrad:SetPoint("TOPLEFT", 1, -1); pgrad:SetPoint("BOTTOMRIGHT", -1, 1); pgrad:SetTexture(WHITE)
    local pp1, pp2 = D.grad.panel[1], D.grad.panel[2]
    JugoUI.Util.SetGradient(pgrad, "VERTICAL", pp1[1], pp1[2], pp1[3], pp1[4] or 1, pp2[1], pp2[2], pp2[3], pp2[4] or 1)
    local content = CreateFrame("Frame", nil, panel)
    content:SetPoint("TOPLEFT", 16, -14)
    content:SetPoint("BOTTOMRIGHT", -16, 14)
    f.content = content

    -- Nav buttons
    local function Nav(label, point, x, w, acc)
        local b = CreateFrame("Button", nil, f, "BackdropTemplate")
        b:SetSize(w, 30); b:SetPoint(point, x, 16)
        b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = JugoUI.Px(1) })
        b:SetBackdropColor(acc and tr*0.22 or DC.card[1], acc and tg*0.22 or DC.card[2], acc and tb*0.22 or DC.card[3], 1)
        b:SetBackdropBorderColor(acc and tr or 0, acc and tg or 0, acc and tb or 0, 0.9)
        local t = b:CreateFontString(nil, "OVERLAY"); t:SetFont(FONT, 14, ""); t:SetPoint("CENTER"); t:SetText(label); t:SetTextColor(1,1,1); b.text = t
        b:SetScript("OnEnter", function() b:SetBackdropBorderColor(tr,tg,tb,1) end)
        b:SetScript("OnLeave", function() b:SetBackdropBorderColor(acc and tr or 0, acc and tg or 0, acc and tb or 0, 0.9) end)
        return b
    end
    f.backBtn = Nav("< Back", "BOTTOMLEFT", 214, 110, false)
    f.skipBtn = Nav("Skip", "BOTTOMLEFT", 332, 90, false)
    f.nextBtn = Nav("Next >", "BOTTOMRIGHT", -28, 150, true)
    f.backBtn:SetScript("OnClick", function() Setup:GoStep(self.step - 1) end)
    f.skipBtn:SetScript("OnClick", function() Setup:Finish(false) end)
    f.nextBtn:SetScript("OnClick", function()
        if self.step >= #self.pages then Setup:Finish(true) else Setup:GoStep(self.step + 1) end
    end)

    f:SetScript("OnHide", function() if Setup.blocker then Setup.blocker:Hide() end end)
    tinsert(UISpecialFrames, "JugoUI_SetupWizard")

    self.frame = f
    return f
end

local function WipeChild(c)
    for _, ch in ipairs({ c:GetChildren() }) do ch:Hide(); ch:SetParent(nil) end
    for _, r in ipairs({ c:GetRegions() }) do r:Hide() end
end

function Setup:GoStep(n)
    n = math.max(1, math.min(#self.pages, n))
    self.step = n
    local f = self.frame
    WipeChild(f.content)
    local page = self.pages[n]
    page.build(f.content, -4)
    f.pageTitle:SetText(page.title)
    f.stepText:SetText(("Step %d / %d"):format(n, #self.pages))
    f.backBtn:SetShown(n > 1)
    f.nextBtn.text:SetText(n >= #self.pages and "Finish & Reload" or "Next >")
    for i, b in ipairs(f.navBtns) do
        local on = i == n
        b.hl:SetShown(on)
        if on then b.t:SetTextColor(Accent()) else b.t:SetTextColor(rgba(DC.textDim)) end
    end
end

function Setup:Finish(reload)
    JugoUI.db.global.setupComplete = true
    JugoUI.db.global.setupV2Complete = true
    JugoUI.db.global.setupV3Complete = true
    JugoUI.db.global.setupV4Complete = true
    if self.frame then self.frame:Hide() end
    if self.blocker then self.blocker:Hide() end
    if reload then ReloadUI() else print("|cff00cc66JugoUI:|r Setup skipped -- re-run via Settings > General.") end
end

function Setup:Start()
    if not (JugoUI.db and JugoUI.db.profile) then C_Timer.After(0.5, function() self:Start() end); return end
    self:CreateFrame()
    self.blocker:Show(); self.frame:Show()
    self:GoStep(1)
end

function Setup:ShouldRun()
    return not (JugoUI.db and JugoUI.db.global and JugoUI.db.global.setupV4Complete)
end
