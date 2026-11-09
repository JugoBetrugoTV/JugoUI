-- JugoUI Aura Container
-- Retail 12.1 blocks addon code from reading unit auras while they are
-- restricted (combat, arena, M+): every C_UnitAuras query carries
-- RequiresUnitAuraAccess and throws for tainted callers, so any self-rendered
-- buff/debuff display goes blank the moment a fight starts.
--
-- Blizzard's answer is Blizzard_AuraContainer: an "AuraContainer" widget
-- (CustomAuraContainerTemplate) that reads and assigns the auras itself. The
-- addon only supplies layout, filters and the regions of each button (icon,
-- cooldown, stack count, dispel border); the widget drives them securely.
-- This helper builds such a container in the JugoUI look.
--
-- On clients without the template (Classic flavours) Create() returns nil and
-- callers keep their own renderer, which works there because nothing is
-- restricted.

local ADDON_NAME, JugoUI = ...

local AC = {}
JugoUI.AuraContainer = AC

local TEMPLATE = "CustomAuraContainerTemplate"
local FONT = (JugoUI.Design and JugoUI.Design.font.normal) or "Fonts/ARIALN.TTF"
local available

function AC.IsAvailable()
    if available ~= nil then return available end
    available = false
    if not (JugoUI.IS_MAINLINE and CustomAuraContainerAuraProcessingPolicy
            and AuraContainerSortMethod and AnchorUtil
            and AnchorUtil.FlowLayoutAxis and AnchorUtil.FlowDirection) then
        return false
    end
    if C_XMLUtil and C_XMLUtil.GetTemplateInfo then
        available = C_XMLUtil.GetTemplateInfo(TEMPLATE) ~= nil
    else
        available = true
    end
    return available
end

local function LayoutOptions(cfg)
    local spacing = cfg.spacing or 4
    return {
        elementSpacing = spacing,
        lineSpacing = spacing,
        elementWidth = cfg.size,
        elementHeight = cfg.size,
    }
end

-- Anchor corner + growth. The container frame is pinned to the same corner of
-- its parent, so growing left keeps the right edge where the player put it.
local function ApplyLayout(container)
    local cfg = container.jugoCfg
    local FD = AnchorUtil.FlowDirection
    local left = cfg.growth == "LEFT"
    local up = cfg.vertical == "UP"
    local anchor = (up and "BOTTOM" or "TOP") .. (left and "RIGHT" or "LEFT")
    local perRow = math.max(1, cfg.perRow or 12)
    local spacing = cfg.spacing or 4

    container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
    container:SetFlowLayoutAnchorPoint(anchor)
    container:SetFlowLayoutGrowthDirection(left and FD.Left or FD.Right, up and FD.Up or FD.Down)
    container:SetFlowLayoutPadding(0, 0, 0, 0)
    container:SetFlowLayoutMaximumLineSize(perRow * cfg.size + (perRow - 1) * spacing)

    container:ClearAllPoints()
    container:SetPoint(anchor, container:GetParent(), anchor, 0, 0)
end

-- Regions for one aura button. Called by the container whenever it creates a
-- frame for the group; cfg is read live so later settings changes apply to
-- buttons created afterwards too.
local function InitButton(button, cfg)
    local size = cfg.size
    button:SetSize(size, size)

    -- JugoUI look: black 1px frame behind a cropped icon
    local bg = button:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 1)
    button.jugoBG = bg

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.Icon = icon
    button:SetIcon(icon)

    local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    cd:SetAllPoints(icon)
    cd:SetDrawEdge(false)
    cd:SetReverse(true)
    cd:SetHideCountdownNumbers(not cfg.showDuration)
    if JugoUI.Util.StyleCooldownText then JugoUI.Util.StyleCooldownText(cd, size) end
    button.Cooldown = cd
    button:SetDurationCooldown(cd)

    -- stack count must sit above the cooldown swipe
    local textHolder = CreateFrame("Frame", nil, button)
    textHolder:SetAllPoints()
    textHolder:SetFrameLevel(cd:GetFrameLevel() + 5)
    local count = textHolder:CreateFontString(nil, "OVERLAY")
    count:SetFont(FONT, size > 30 and 11 or 9, "OUTLINE")
    count:SetPoint("BOTTOMRIGHT", -1, 1)
    count:SetTextColor(1, 1, 1)
    button.Count = count
    button:SetApplicationCount(count)

    if cfg.dispelBorder and CustomAuraButtonDispelTypeTextureStyle then
        local border = button:CreateTexture(nil, "OVERLAY", nil, 7)
        border:SetPoint("TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", 1, -1)
        button.DispelBorder = border
        button:AddDispelTypeTexture(border, {
            style = CustomAuraButtonDispelTypeTextureStyle.Border,
            showWhenHarmful = true,
            showWithoutDispelType = true,
        })
    end

    -- Optional niceties: guarded, their exact signatures are not documented.
    if button.SetTooltipAnchorPoint then
        pcall(button.SetTooltipAnchorPoint, button, cfg.tooltipAnchor or "ANCHOR_BOTTOMLEFT", 0, 0)
    end
    if cfg.cancelOnRightClick and button.SetCancelAuraButtons then
        pcall(button.SetCancelAuraButtons, button, "RightButton")
    end
    if cfg.onInit then cfg.onInit(button) end
end

-- cfg:
--   unit, key, filter ("HELPFUL" / "HARMFUL", may carry extra tokens)
--   size, spacing, perRow, max
--   growth ("LEFT" / "RIGHT"), vertical ("DOWN" / "UP")
--   showDuration, dispelBorder, cancelOnRightClick, tooltipAnchor
--   sortMethod (AuraContainerSortMethod.*), onInit(button)
function AC.Create(parent, cfg)
    if not AC.IsAvailable() then return nil end
    local ok, container = pcall(CreateFrame, "AuraContainer", nil, parent, TEMPLATE)
    if not ok or not container then return nil end

    container.jugoCfg = cfg
    ApplyLayout(container)

    container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.ProcessAura, {})
    container:AddAuraGroup(cfg.key, cfg.filter, {
        maxFrameCount = cfg.max or 40,
        sortMethod = cfg.sortMethod or AuraContainerSortMethod.Default,
        sortDirection = AuraContainerSortDirection.Normal,
        layout = LayoutOptions(cfg),
        -- The container passes the new frame; accept it in either position so
        -- a closure-style call (owner, frame) works as well.
        initializeFrame = function(a, b)
            local button = (type(a) == "table" and a.SetIcon) and a or b
            if button then InitButton(button, cfg) end
        end,
    })

    container:SetUnit(cfg.unit)
    container:SetEnabled(true)
    return container
end

-- Live settings change (size, per row, growth, max, duration text).
function AC.Update(container, changes)
    if not container or not container.jugoCfg then return end
    local cfg = container.jugoCfg
    if changes then
        for k, v in pairs(changes) do cfg[k] = v end
    end

    ApplyLayout(container)
    if container:HasAuraGroup(cfg.key) then
        container:SetAuraGroupLayout(cfg.key, LayoutOptions(cfg))
        container:SetAuraGroupMaxFrameCount(cfg.key, cfg.max or 40)
        -- buttons that already exist keep their creation size otherwise
        local n = container:GetAuraGroupFrameCount(cfg.key) or 0
        for i = 1, n do
            local button = container:GetAuraGroupFrame(cfg.key, i)
            if button then
                button:SetSize(cfg.size, cfg.size)
                if button.Cooldown then
                    button.Cooldown:SetHideCountdownNumbers(not cfg.showDuration)
                end
            end
        end
    end
    container:UpdateAllAuras()
end
