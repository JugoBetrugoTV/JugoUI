-- JugoUI Skin
-- Central "art slot" registry for the composed frames (unit frames, cast bars,
-- class resources). Each frame type is built from named slots that point at
-- texture files. To re-theme the whole UI you either:
--   (a) overwrite the TGA files at these paths (Wayfarer-style: drop painted
--       art in, no code change), or
--   (b) point a slot at a different file here.
-- The frame modules ask Skin for their textures + use the shared builders below,
-- so the look lives in ONE place and painted art slots straight in.

local ADDON_NAME, JugoUI = ...
local Util = JugoUI.Util

JugoUI.Skin = JugoUI.Skin or {}
local Skin = JugoUI.Skin

local TEX   = "Interface\\AddOns\\JugoUI\\Textures\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"

-- ---------------------------------------------------------------------------
-- Art slots per composed frame type. Defaults point at the existing textures
-- (so nothing changes visually today); painted art replaces the same files.
-- ---------------------------------------------------------------------------
Skin.slots = {
    unitframe = {
        panel        = TEX .. "HQ_PanelBG",            -- glossy body behind the bars (tinted dark)
        healthFill   = TEX .. "HQ_HealthBar",          -- health statusbar fill
        powerFill    = TEX .. "HQ_PowerBar",           -- power statusbar fill
        spark        = TEX .. "UF_Spark",
        shadow       = TEX .. "HQ_Shadow",
        portraitRing = TEX .. "UnitFrames\\PortraitRing",
        border       = TEX .. "UnitFrames\\Border",    -- ornate overlay frame (needs HOLLOW art)
    },
    castbar = {
        panel      = TEX .. "HQ_PanelBG",
        background = TEX .. "CastBar\\Background",
        fill       = TEX .. "CastBar\\Fill",
        spark      = TEX .. "CastBar\\Spark",
        shadow     = TEX .. "HQ_Shadow",
        glow       = TEX .. "HQ_Glow",
        border     = TEX .. "CastBar\\Border",         -- ornate overlay frame (needs HOLLOW art)
    },
    classpower = {
        fill        = TEX .. "HQ_PowerBar",            -- pip fill (statusbar style)
        activeFmt   = TEX .. "ClassResources\\%s_Active",
        inactiveFmt = TEX .. "ClassResources\\%s_Inactive",
    },
    settings = {
        background = TEX .. "Config\\Window_BG",       -- full settings-window body art
        border     = TEX .. "Config\\Window_Border",   -- ornate window frame (HOLLOW)
    },
}

-- Painted ornate border overlays are OFF until real HOLLOW border art exists
-- (current placeholder borders would cover frame content). Flip to true once
-- painted frames are dropped in -- then all composed frames get the overlay.
Skin.useOrnateBorder = false

-- Get a slot texture path (falls back to a safe white texture).
function Skin:Tex(frameType, slot)
    local t = self.slots[frameType]
    return (t and t[slot]) or WHITE
end

-- Class-resource gem path for a given resource key ("ComboPoint", "Chi", ...).
function Skin:ClassPowerTex(key, active)
    local t = self.slots.classpower
    local fmt = active and t.activeFmt or t.inactiveFmt
    return fmt:format(key)
end

-- ---------------------------------------------------------------------------
-- Shared builders -- the modules call these so all composed frames share the
-- exact same layering/gloss and a single swap point for art.
-- ---------------------------------------------------------------------------

-- Standard "glass" treatment over a status bar: a soft vertical gloss
-- (light top -> shaded bottom) plus a 1px highlight along the top edge.
function Skin:StyleBarGloss(bar)
    local gloss = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    gloss:SetAllPoints()
    gloss:SetTexture(WHITE)
    if Util and Util.SetGradient then
        Util.SetGradient(gloss, "VERTICAL", 1, 1, 1, 0.12, 0, 0, 0, 0.40)
    end
    local glass = bar:CreateTexture(nil, "OVERLAY", nil, 3)
    glass:SetPoint("TOPLEFT", 0, 0)
    glass:SetPoint("TOPRIGHT", 0, 0)
    glass:SetHeight(JugoUI.Px(1))
    glass:SetColorTexture(1, 1, 1, 0.18)
    bar._gloss, bar._glass = gloss, glass
    -- Flat style: hide the gloss so bars match the action-bar look.
    if Util and Util.IsFlat and Util.IsFlat() then
        gloss:Hide(); glass:Hide()
    end
    return gloss
end

-- Ornate border overlay drawn ON TOP of a frame. Hollow painted art frames the
-- content. Returns the texture, or nil when ornate borders are disabled.
function Skin:AddBorderOverlay(frame, frameType, inset)
    if not self.useOrnateBorder then return nil end
    inset = inset or 0
    local b = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    b:SetPoint("TOPLEFT", -inset, inset)
    b:SetPoint("BOTTOMRIGHT", inset, -inset)
    b:SetTexture(self:Tex(frameType, "border"))
    frame._skinBorder = b
    return b
end
