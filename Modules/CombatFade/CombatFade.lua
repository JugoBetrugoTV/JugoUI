-- JugoUI Combat Fade -- fades action bars, bags and the micro menu out of combat
-- and brings them back instantly in combat or on mouseover, for a clean PvP UI.
-- Pure SetAlpha (no secure ops, no taint). Also bundles two small QoL toggles:
-- hide the player hit indicator and filter the spammy red error text.

local ADDON_NAME, JugoUI = ...

local CombatFade = JugoUI.Core:CreateModule("CombatFade", true)
JugoUI.CombatFade = CombatFade

CombatFade.defaults = {
    enabled = false,        -- opt-in
    fadedAlpha = 0.0,       -- alpha when faded out
    fadeDuration = 0.25,
    fadeBars = true,
    fadeBags = true,
    fadeMicroMenu = true,
    hideHitIndicator = false,
    hideErrors = false,
}

local POLL_INTERVAL = 0.2

-- ---- targets ----------------------------------------------------------------
function CombatFade:ResolveTargets()
    local t = {}
    if self:GetSetting("fadeBars") then
        if JugoUI.CustomBars and JugoUI.CustomBars.bars then
            for _, bar in pairs(JugoUI.CustomBars.bars) do t[#t + 1] = bar end
        else
            for _, name in ipairs({ "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
                                    "MultiBarRight", "MultiBarLeft" }) do
                if _G[name] then t[#t + 1] = _G[name] end
            end
        end
    end
    if self:GetSetting("fadeBags") then
        local bags = _G.BagsBar or _G.MainMenuBarBackpackButton
        if bags then t[#t + 1] = bags end
    end
    if self:GetSetting("fadeMicroMenu") then
        local micro = _G.MicroMenuContainer or _G.MicroMenu
        if micro then t[#t + 1] = micro end
    end
    self.targets = t
    return t
end

local function FadeTo(frame, target, duration)
    local cur = frame:GetAlpha() or 1
    if math.abs(cur - target) < 0.02 then
        frame:SetAlpha(target)
    elseif target > cur then
        UIFrameFadeIn(frame, duration, cur, target)
    else
        UIFrameFadeOut(frame, duration, cur, target)
    end
end

function CombatFade:SetState(faded)
    if self.faded == faded then return end
    self.faded = faded
    local alpha = faded and self:GetSetting("fadedAlpha") or 1
    local duration = self:GetSetting("fadeDuration") or 0.25
    for _, frame in ipairs(self.targets or {}) do
        FadeTo(frame, alpha, duration)
    end
end

local function IsMouseOverTree(frame)
    if frame.IsMouseOver and frame:IsMouseOver() then return true end
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do
            if child.IsMouseOver and child:IsMouseOver() then return true end
        end
    end
    return false
end

function CombatFade:MouseOverTargets()
    for _, frame in ipairs(self.targets or {}) do
        if IsMouseOverTree(frame) then return true end
    end
    return false
end

local function EditModeActive()
    return EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive
        and EditModeManagerFrame:IsEditModeActive()
end

-- Decide faded/visible. Visible in combat, while mousing over, or in Edit Mode.
function CombatFade:Evaluate()
    if EditModeActive() or InCombatLockdown() or self:MouseOverTargets() then
        self:SetState(false)
    else
        self:SetState(true)
    end
    -- Mouseover polling only makes sense out of combat.
    if self.poller then self.poller:SetShown(not InCombatLockdown()) end
end

-- ---- hit indicator + error text ---------------------------------------------
function CombatFade:ApplyHitIndicator()
    if not self:GetSetting("hideHitIndicator") then return end
    pcall(function()
        local content = PlayerFrame and PlayerFrame.PlayerFrameContent
        local main = content and content.PlayerFrameContentMain
        if main and main.HitIndicator then main.HitIndicator:Hide() end
        if PetHitIndicator and not self.petHooked then
            self.petHooked = true
            hooksecurefunc(PetHitIndicator, "Show", PetHitIndicator.Hide)
        end
    end)
end

-- Messages dropped by the error filter. Built once from whatever constants this
-- client defines (a missing constant must not turn into an empty-string match).
local suppressed
local function IsSuppressedError(msg)
    if type(msg) ~= "string" then return false end
    if not suppressed then
        suppressed = {}
        for _, key in ipairs({ "ERR_OUT_OF_RANGE", "ERR_OUT_OF_ENERGY", "ERR_OUT_OF_RAGE",
                               "ERR_OUT_OF_FOCUS", "ERR_OUT_OF_MANA", "ERR_SPELL_COOLDOWN",
                               "SPELL_FAILED_NOT_BEHIND", "SPELL_FAILED_UNIT_NOT_INFRONT" }) do
            local text = _G[key]
            if type(text) == "string" and text ~= "" then suppressed[text] = true end
        end
    end
    if suppressed[msg] then return true end
    local notReady = _G.SPELL_FAILED_NOT_YET_RECOVERED
    return type(notReady) == "string" and msg:find(notReady, 1, true) ~= nil
end

-- UIErrorsFrame shows the red errors it receives through UI_ERROR_MESSAGE. To hide some of them the
-- frame is taken off that event and our own listener forwards the others by CALLING
-- UIErrorsFrame:AddMessage. Never replace AddMessage itself: a function stored in a Blizzard frame
-- is called by Blizzard's secure code, which then runs tainted (blocked actions on every click).
function CombatFade:ApplyErrorFilter(forceOff)
    local frame = _G.UIErrorsFrame
    if not frame then return end
    local want = (not forceOff) and self:GetSetting("hideErrors") and true or false
    if want then
        if not self.errListener then
            local listener = CreateFrame("Frame")
            listener:SetScript("OnEvent", function(_, _, a, b)
                local text = b
                if text == nil then text = a end            -- older clients pass the message alone
                if IsSuppressedError(text) then return end
                if type(text) == "string" then frame:AddMessage(text, 1.0, 0.1, 0.1, 1.0) end
            end)
            self.errListener = listener
        end
        pcall(frame.UnregisterEvent, frame, "UI_ERROR_MESSAGE")
        pcall(self.errListener.RegisterEvent, self.errListener, "UI_ERROR_MESSAGE")
        self.errFiltering = true
    elseif self.errFiltering then
        if self.errListener then self.errListener:UnregisterEvent("UI_ERROR_MESSAGE") end
        -- the QoL option "hide the error frame" keeps the frame off the event on purpose
        if not (JugoUI.QoL and JugoUI.QoL.errorsHidden) then
            pcall(frame.RegisterEvent, frame, "UI_ERROR_MESSAGE")
        end
        self.errFiltering = false
    end
end

-- ---- lifecycle --------------------------------------------------------------
function CombatFade:Refresh()
    self:ResolveTargets()
    self:ApplyHitIndicator()
    self:ApplyErrorFilter()
    self.faded = nil   -- force a re-evaluation
    self:Evaluate()
end

function CombatFade:OnEnable()
    self:RegisterEvent("PLAYER_REGEN_DISABLED", "Evaluate")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "Evaluate")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "Refresh")

    -- Throttled mouseover poll; shown only while enabled and out of combat.
    if not self.poller then
        local poller = CreateFrame("Frame")
        local acc = 0
        poller:SetScript("OnUpdate", function(_, elapsed)
            acc = acc + elapsed
            if acc < POLL_INTERVAL then return end
            acc = 0
            CombatFade:Evaluate()
        end)
        self.poller = poller
    end

    self:Refresh()
    -- Other modules (custom bars, micro menu) build their frames a moment later.
    C_Timer.After(1, function()
        if self:IsEnabled() then self:Refresh() end
    end)
end

function CombatFade:OnDisable()
    self:ApplyErrorFilter(true)   -- give UI_ERROR_MESSAGE back to Blizzard's frame
    if self.poller then self.poller:Hide() end
    self:SetState(false)       -- bring everything back
    self.faded = nil
end

function CombatFade:OnUpdate()
    self:Refresh()
end

-- Called by the config widgets.
function CombatFade:ApplySettings()
    if self:Sync() then self:Refresh() end
end
