-- JugoUI Cooldown Skin
-- An OPTIONAL skin (off by default) for Blizzard's Cooldown Manager (the four viewers
-- EssentialCooldownViewer, UtilityCooldownViewer, BuffIconCooldownViewer, BuffBarCooldownViewer).
-- It gives their icons the same "cell" look as the JugoUI action bars: matte body, 1px ring,
-- zoomed icon, flat bar texture, our font.
--
-- Rules this module keeps, because these frames belong to Blizzard:
--   * nothing is replaced and no function of a Blizzard table is overwritten; the only hooks are
--     hooksecurefunc / HookScript (they run AFTER Blizzard's code and never taint it) and they only
--     schedule a pass 50 ms later;
--   * what we add (ring, background) lives on OUR OWN child frames; our state lives in a weak table
--     of our own, not as fields on Blizzard's frames;
--   * everything we change on a Blizzard region (icon coordinates / anchors / masks, overlay alpha,
--     fonts, bar texture) is recorded first and handed back when the module or an option is switched off;
--   * every field is probed before use and every step runs under pcall: the field names are not
--     public API, so a client that names them differently simply gets no skin instead of an error.
--   * the layout itself (size, position, number of icons) is never touched: that stays the
--     Edit Mode's job.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local CS = JugoUI.Core:CreateModule("CooldownSkin", true)
JugoUI.CooldownSkin = CS

CS.defaults = {
    enabled = false,        -- opt-in
    essential = true,       -- which viewers are skinned
    utility = true,
    buffs = true,
    bars = true,
    ring = true,            -- cell body + ring, icon inset by one pixel
    zoom = true,            -- crop the icon edge (like the action bars)
    flat = true,            -- drop Blizzard's rounded mask / overlay, flat bar texture
    textScale = 100,        -- percent of Blizzard's text size
}

local VIEWERS = {
    { key = "essential", global = "EssentialCooldownViewer", kind = "icon" },
    { key = "utility",   global = "UtilityCooldownViewer",   kind = "icon" },
    { key = "buffs",     global = "BuffIconCooldownViewer",  kind = "icon" },
    { key = "bars",      global = "BuffBarCooldownViewer",   kind = "bar" },
}
CS.viewers = VIEWERS

local FLAT_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local REFRESH_METHODS = { "RefreshLayout", "RefreshData", "OnAcquireItemFrame" }

local skinned = setmetatable({}, { __mode = "k" })   -- item frame -> our record (never a field on the frame)
CS.skinned = skinned                                 -- read-only view for the tests
local hooked = setmetatable({}, { __mode = "k" })    -- viewer -> true

-- ---- helpers -----------------------------------------------------------------------------------
local function IsObject(o)
    return type(o) == "table" and type(o.GetObjectType) == "function"
end

local function Forbidden(frame)
    return type(frame.IsForbidden) == "function" and frame:IsForbidden() or false
end

-- The viewer's item frames: its own list when it has one, else its direct children that look like items.
local function ItemsOf(viewer, kind)
    local found = {}
    local function consider(child)
        if IsObject(child) and not Forbidden(child) then
            local icon = child.Icon
            local looks = IsObject(icon) and (kind ~= "bar" or IsObject(child.Bar))
            if looks then found[#found + 1] = child end
        end
    end
    if type(viewer.GetItemFrames) == "function" then
        local ok, list = pcall(viewer.GetItemFrames, viewer)
        if ok and type(list) == "table" then
            for _, child in ipairs(list) do consider(child) end
            return found
        end
    end
    local ok, kids = pcall(function() return { viewer:GetChildren() } end)
    if ok and type(kids) == "table" then
        for _, child in ipairs(kids) do consider(child) end
    end
    return found
end

-- A body + ring host: our own frame, one level below the item so Blizzard's icon draws over it.
local function MakeHost(item, target)
    local host = CreateFrame("Frame", nil, item)
    host:SetAllPoints(target)
    host:SetFrameLevel(math.max(0, (item:GetFrameLevel() or 1) - 1))
    Util.AddCell(host)
    return host
end

local function Remember(list, key, value)
    if list[key] == nil then list[key] = value end
end

-- ---- icon -----------------------------------------------------------------------------------------
local function RecordIcon(state, icon)
    if state.icon then return end
    local rec = { region = icon, coords = { icon:GetTexCoord() }, points = {}, masks = {} }
    for i = 1, (icon:GetNumPoints() or 0) do
        local p, rel, rp, x, y = icon:GetPoint(i)
        rec.points[i] = { p, rel, rp, x, y }
    end
    if type(icon.GetNumMaskTextures) == "function" then
        for i = 1, (icon:GetNumMaskTextures() or 0) do
            rec.masks[i] = icon:GetMaskTexture(i)
        end
    end
    state.icon = rec
end

local function RestoreIcon(state)
    local rec = state.icon
    if not rec then return end
    local icon = rec.region
    if #rec.coords == 8 then icon:SetTexCoord(unpack(rec.coords)) end
    if state.iconMoved then
        icon:ClearAllPoints()
        for _, p in ipairs(rec.points) do icon:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
        state.iconMoved = false
    end
    if state.masksOff then
        for _, mask in ipairs(rec.masks) do icon:AddMaskTexture(mask) end
        state.masksOff = false
    end
end

local function StyleIcon(self, state, icon, anchor)
    RecordIcon(state, icon)
    local rec = state.icon
    local ring, zoom, flat = self:GetSetting("ring"), self:GetSetting("zoom"), self:GetSetting("flat")

    if zoom then
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    elseif #rec.coords == 8 then
        icon:SetTexCoord(unpack(rec.coords))
    end

    -- anchor = the frame whose cell the icon sits in (nil: the icon keeps its place, e.g. on a bar,
    -- where its own region is the cell)
    if ring and anchor then
        local d = Util.Px(1)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", anchor, "TOPLEFT", d, -d)
        icon:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -d, d)
        state.iconMoved = true
    elseif state.iconMoved then
        icon:ClearAllPoints()
        for _, p in ipairs(rec.points) do icon:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
        state.iconMoved = false
    end

    if flat and not state.masksOff then
        for _, mask in ipairs(rec.masks) do icon:RemoveMaskTexture(mask) end
        state.masksOff = #rec.masks > 0
    elseif not flat and state.masksOff then
        for _, mask in ipairs(rec.masks) do icon:AddMaskTexture(mask) end
        state.masksOff = false
    end
end

-- ---- Blizzard's own overlay / border textures ------------------------------------------------------
local function IsOverlay(region, icon)
    if region == icon or not IsObject(region) or region:GetObjectType() ~= "Texture" then return false end
    if type(region.GetAtlas) ~= "function" then return false end
    local atlas = region:GetAtlas()
    if type(atlas) ~= "string" then return false end
    atlas = atlas:lower()
    if atlas:find("debuff", 1, true) or atlas:find("range", 1, true) then return false end
    return atlas:find("overlay", 1, true) ~= nil or atlas:find("border", 1, true) ~= nil
end

local function SetOverlays(state, item, icon, hidden)
    state.overlays = state.overlays or {}
    if hidden then
        local regions = { item:GetRegions() }
        for _, region in ipairs(regions) do
            if IsOverlay(region, icon) then
                Remember(state.overlays, region, region:GetAlpha() or 1)
                region:SetAlpha(0)
            end
        end
    end
    if not hidden then
        for region, alpha in pairs(state.overlays) do
            region:SetAlpha(alpha or 1)
            state.overlays[region] = nil
        end
    end
end

-- ---- texts --------------------------------------------------------------------------------------------
local function TextTargets(item, kind)
    local out, seen = {}, {}
    local function add(o)
        if type(o) == "table" and not seen[o] and type(o.SetFont) == "function" and type(o.GetFont) == "function" then
            seen[o] = true
            out[#out + 1] = o
        end
    end
    local apps = item.Applications
    if type(apps) == "table" then add(apps); add(apps.Applications) end
    local charges = item.ChargeCount
    if type(charges) == "table" then add(charges); add(charges.Current) end
    if kind == "bar" then
        add(item.Duration); add(item.Name)
        local bar = item.Bar
        if type(bar) == "table" then add(bar.Duration); add(bar.Name) end
    end
    return out
end

local function StyleTexts(self, state, item, kind, apply)
    state.fonts = state.fonts or {}
    if apply then
        local font = (JugoUI.Design and JugoUI.Design.font and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
        local scale = (tonumber(self:GetSetting("textScale")) or 100) / 100
        for _, fs in ipairs(TextTargets(item, kind)) do
            if not state.fonts[fs] then
                local f, size, flags = fs:GetFont()
                if f and size then state.fonts[fs] = { f, size, flags } end
            end
            local rec = state.fonts[fs]
            if rec then fs:SetFont(font, math.max(8, math.floor(rec[2] * scale + 0.5)), "OUTLINE") end
        end
    else
        for fs, rec in pairs(state.fonts) do
            fs:SetFont(rec[1], rec[2], rec[3])
            state.fonts[fs] = nil
        end
    end
end

-- ---- bar kind -----------------------------------------------------------------------------------------
local BAR_BACKGROUNDS = { "BarBG", "Background", "BG" }

local function StyleBar(self, state, item)
    local bar = item.Bar
    if not IsObject(bar) then return end
    local ring, flat = self:GetSetting("ring"), self:GetSetting("flat")

    if ring then
        if not state.barHost then state.barHost = MakeHost(item, bar) end
        Util.CellShow(state.barHost, true)
    elseif state.barHost then
        Util.CellShow(state.barHost, false)
    end

    -- Blizzard's own bar background is hidden while our cell body is behind the bar
    state.barBackgrounds = state.barBackgrounds or {}
    for _, name in ipairs(BAR_BACKGROUNDS) do
        local bg = bar[name]
        if IsObject(bg) and type(bg.SetAlpha) == "function" then
            if ring then
                Remember(state.barBackgrounds, bg, bg:GetAlpha() or 1)
                bg:SetAlpha(0)
            elseif state.barBackgrounds[bg] ~= nil then
                bg:SetAlpha(state.barBackgrounds[bg])
                state.barBackgrounds[bg] = nil
            end
        end
    end

    if type(bar.GetStatusBarTexture) == "function" and type(bar.SetStatusBarTexture) == "function" then
        if flat then
            if not state.barTexture then
                local tex = bar:GetStatusBarTexture()
                local original = IsObject(tex) and ((tex.GetAtlas and tex:GetAtlas()) or (tex.GetTexture and tex:GetTexture())) or nil
                state.barTexture = { value = original }
            end
            bar:SetStatusBarTexture(FLAT_TEXTURE)
            state.barFlat = true
        elseif state.barFlat then
            if state.barTexture and state.barTexture.value then bar:SetStatusBarTexture(state.barTexture.value) end
            state.barFlat = false
        end
    end
end

local function UnstyleBar(state)
    if state.barHost then Util.CellShow(state.barHost, false) end
    for bg, alpha in pairs(state.barBackgrounds or {}) do
        bg:SetAlpha(alpha or 1)
        state.barBackgrounds[bg] = nil
    end
    if state.barFlat and state.barTexture and state.barTexture.value and IsObject(state.item and state.item.Bar) then
        state.item.Bar:SetStatusBarTexture(state.barTexture.value)
    end
    state.barFlat = false
end

-- ---- one item ---------------------------------------------------------------------------------------------
local function Run(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and JugoUI.Util.Debug then JugoUI.Util.Debug("CooldownSkin " .. label .. ": " .. tostring(err)) end
    return ok
end

function CS:SkinItem(def, item)
    local state = skinned[item]
    if not state then
        state = { item = item }
        skinned[item] = state
    end
    local icon = item.Icon
    if not IsObject(icon) then return end

    local ring = self:GetSetting("ring")
    if ring then
        if not state.host then state.host = MakeHost(item, def.kind == "bar" and icon or item) end
        Util.CellShow(state.host, true)
    elseif state.host then
        Util.CellShow(state.host, false)
    end

    Run("icon", StyleIcon, self, state, icon, def.kind ~= "bar" and item or nil)
    Run("overlay", SetOverlays, state, item, icon, self:GetSetting("flat"))
    Run("texts", StyleTexts, self, state, item, def.kind, true)
    if def.kind == "bar" then Run("bar", StyleBar, self, state, item) end
end

function CS:UnskinItem(item)
    local state = skinned[item]
    if not state then return end
    if state.host then Util.CellShow(state.host, false) end
    Run("restore icon", RestoreIcon, state)
    Run("restore overlay", SetOverlays, state, item, state.icon and state.icon.region, false)
    Run("restore texts", StyleTexts, self, state, item, "icon", false)
    Run("restore bar", UnstyleBar, state)
    skinned[item] = nil
end

-- ---- viewers ------------------------------------------------------------------------------------------------
function CS:Schedule()
    if self.pending or not self.active then return end
    self.pending = true
    C_Timer.After(0.05, function()
        CS.pending = false
        if CS.active then CS:Pass() end
    end)
end

function CS:HookViewer(viewer)
    if hooked[viewer] then return end
    hooked[viewer] = 0
    local count = 0
    local function onChange() CS:Schedule() end
    for _, name in ipairs(REFRESH_METHODS) do
        if type(viewer[name]) == "function" and pcall(hooksecurefunc, viewer, name, onChange) then
            count = count + 1
        end
    end
    if type(viewer.HookScript) == "function" and pcall(viewer.HookScript, viewer, "OnShow", onChange) then
        count = count + 1
    end
    hooked[viewer] = count
    -- no known refresh entry point on this client: a slow check instead of hooks
    if count == 0 then self.needsPoll = true end
end

function CS:SkinViewer(def)
    local viewer = _G[def.global]
    if not IsObject(viewer) or Forbidden(viewer) then return end
    self:HookViewer(viewer)
    for _, item in ipairs(ItemsOf(viewer, def.kind)) do
        Run("item", self.SkinItem, self, def, item)
    end
end

function CS:UnskinViewer(def)
    local viewer = _G[def.global]
    if not IsObject(viewer) then return end
    for _, item in ipairs(ItemsOf(viewer, def.kind)) do
        self:UnskinItem(item)
    end
end

-- Items that were skinned but have left their viewer (a changed layout) are cleaned up too.
function CS:UnskinAll()
    local list = {}
    for item in pairs(skinned) do list[#list + 1] = item end
    for _, item in ipairs(list) do self:UnskinItem(item) end
end

function CS:Pass()
    if not self.active then return end
    for _, def in ipairs(VIEWERS) do
        if self:GetSetting(def.key) then
            Run("viewer " .. def.key, self.SkinViewer, self, def)
        else
            Run("viewer " .. def.key, self.UnskinViewer, self, def)
        end
    end
    if self.needsPoll and not self.ticker and C_Timer.NewTicker then
        self.ticker = C_Timer.NewTicker(1, function() CS:Schedule() end)
    end
end

-- ---- lifecycle --------------------------------------------------------------------------------------------------
function CS:OnAddonLoaded(_, name)
    if type(name) == "string" and name:find("CooldownViewer", 1, true) then self:Schedule() end
end

function CS:OnEnable()
    self.enabled = true
    self.active = true
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_SPECIALIZATION_CHANGED", "TRAIT_CONFIG_UPDATED",
                             "EDIT_MODE_LAYOUTS_UPDATED" }) do
        self:RegisterEventSafe(event, "Schedule")
    end
    self:RegisterEventSafe("ADDON_LOADED", "OnAddonLoaded")
    self:Schedule()
end

function CS:OnDisable()
    self.enabled = false
    self.active = false
    self.pending = false
    if self.ticker then self.ticker:Cancel(); self.ticker = nil end
    pcall(self.UnregisterAllEvents, self)
    self:UnskinAll()
end

-- Called by the config widgets.
function CS:ApplySettings()
    local wasActive = self.active
    if self:Sync() and wasActive and self.active then
        self:UnskinAll()        -- an option may have been switched off: start from the originals
        self:Pass()
    end
end

-- The Visibility module fades the viewers through this.
function CS:Frames()
    local list = {}
    for _, def in ipairs(VIEWERS) do
        local viewer = _G[def.global]
        if IsObject(viewer) then list[#list + 1] = viewer end
    end
    return list
end
