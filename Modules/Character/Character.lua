-- JugoUI Character Module
-- Disabled - Character frame left as default Blizzard UI

local ADDON_NAME, JugoUI = ...

local Character = {}
JugoUI.Character = Character

-- Module is disabled - no functionality
function Character:OnInitialize() end
function Character:OnEnable() end
function Character:OnDisable() end

-- Register with Core (empty module)
local function RegisterModule()
    if JugoUI.Core and JugoUI.Core.RegisterModule then
        JugoUI.Core:RegisterModule("Character", Character)
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    RegisterModule()
end)
