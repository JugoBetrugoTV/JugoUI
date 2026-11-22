-- JugoUI Style presets -- the look of every "cell" (action buttons, auras, unit frames ...) in one click.
--
-- A preset changes the shared surface tokens (JugoUI.Surface: body colour / alpha, ring colour / alpha,
-- bar backgrounds) and may carry an accent colour. The tokens are read when a frame is built, so a new
-- preset is fully applied after /reload; the chosen id is stored in the profile (general.stylePreset).

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

local StylePresets = {}
JugoUI.StylePresets = StylePresets

StylePresets.list = {
    { id = "slate",    name = "Slate",    desc = "Standard: mattes Dunkelgrau, zarter Ring",
      cell = { 0.070, 0.075, 0.090, 0.95 }, ring = { 1, 1, 1, 0.12 }, barBg = { 0.095, 0.100, 0.115, 0.95 }, powerBg = { 0.075, 0.080, 0.095, 0.95 } },
    { id = "graphite", name = "Graphite", desc = "Dunkler und ruhiger, schwacher Ring",
      cell = { 0.040, 0.042, 0.048, 0.97 }, ring = { 1, 1, 1, 0.07 }, barBg = { 0.070, 0.073, 0.082, 0.96 }, powerBg = { 0.055, 0.058, 0.066, 0.96 } },
    { id = "glass",    name = "Glass",    desc = "Halbtransparent mit hellerem Ring",
      cell = { 0.050, 0.060, 0.080, 0.70 }, ring = { 1, 1, 1, 0.20 }, barBg = { 0.080, 0.090, 0.110, 0.70 }, powerBg = { 0.060, 0.070, 0.090, 0.70 } },
    { id = "midnight", name = "Midnight", desc = "Bläuliche Flächen, blauer Ring und Akzent",
      cell = { 0.040, 0.055, 0.095, 0.95 }, ring = { 0.55, 0.70, 1, 0.24 }, barBg = { 0.060, 0.080, 0.130, 0.95 }, powerBg = { 0.050, 0.065, 0.110, 0.95 },
      accent = { 0.35, 0.55, 1.0 } },
    { id = "contrast", name = "Contrast", desc = "Sehr dunkel mit deutlichem hellem Ring",
      cell = { 0.015, 0.015, 0.020, 1 }, ring = { 1, 1, 1, 0.38 }, barBg = { 0.050, 0.050, 0.060, 1 }, powerBg = { 0.035, 0.035, 0.045, 1 } },
}
StylePresets.byId = {}
for _, p in ipairs(StylePresets.list) do StylePresets.byId[p.id] = p end

local function Copy(dst, src)
    for i = 1, 4 do dst[i] = src[i] end
end

-- Change the shared surface tokens in place (frames that already exist keep their old colours until
-- they are rebuilt / the UI is reloaded).
function StylePresets:ApplySurface(id)
    local p = self.byId[id] or self.byId.slate
    local S = Util.Surface
    Copy(S.cell, p.cell);       Copy(S.frame, p.cell)
    Copy(S.ring, p.ring);       Copy(S.border, p.ring)
    Copy(S.barBg, p.barBg);     Copy(S.powerBg, p.powerBg)
    return p
end

function StylePresets:Current()
    local g = JugoUI.db and JugoUI.db.profile and JugoUI.db.profile.general
    local id = g and g.stylePreset
    if type(id) ~= "string" or not self.byId[id] then return "slate" end
    return id
end

-- At startup, BEFORE any module builds a frame.
function StylePresets:Load()
    self:ApplySurface(self:Current())
end

-- The user's choice: stored, tokens changed, accent taken over when the preset has one.
function StylePresets:Choose(id)
    local p = self.byId[id]
    if not p then return false end
    local profile = JugoUI.db and JugoUI.db.profile
    if profile then
        profile.general = profile.general or {}
        profile.general.stylePreset = id
        if p.accent then
            profile.theme = profile.theme or {}
            profile.theme.r, profile.theme.g, profile.theme.b = p.accent[1], p.accent[2], p.accent[3]
        end
    end
    self:ApplySurface(id)
    return true
end

function StylePresets:Choices()
    local list = {}
    for _, p in ipairs(self.list) do list[#list + 1] = { value = p.id, label = p.name } end
    return list
end

function StylePresets:Describe(id)
    local p = self.byId[id]
    return p and p.desc or ""
end
