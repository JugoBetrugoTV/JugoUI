-- JugoUI Localization: English (US) - Default/Base
local ADDON_NAME, JugoUI = ...

-- Initialize locales storage
JugoUI.Locales = JugoUI.Locales or {}
JugoUI.L = JugoUI.L or {}

-- Store English translations (base language)
local L = {}
JugoUI.Locales["enUS"] = L

-- General
L["JugoUI"] = "JugoUI"
L["General"] = "General"
L["Enable"] = "Enable"
L["Disable"] = "Disable"
L["Settings"] = "Settings"
L["Profiles"] = "Profiles"
L["Reset"] = "Reset"
L["Reset to Default"] = "Reset to Default"
L["Apply"] = "Apply"
L["Cancel"] = "Cancel"
L["Close"] = "Close"
L["Toggle"] = "Toggle"
L["Scale"] = "Scale"
L["Alpha"] = "Alpha"
L["Width"] = "Width"
L["Height"] = "Height"
L["Font"] = "Font"
L["Font Size"] = "Font Size"
L["Texture"] = "Texture"
L["Color"] = "Color"
L["Background"] = "Background"
L["Border"] = "Border"
L["Position"] = "Position"
L["Spacing"] = "Spacing"
L["Padding"] = "Padding"
L["Size"] = "Size"
L["Next"] = "Next"
L["Previous"] = "Previous"
L["Skip"] = "Skip"
L["Finish"] = "Finish"
L["All On"] = "All On"
L["All Off"] = "All Off"

-- Modules
L["Unit Frames"] = "Unit Frames"
L["Action Bars"] = "Action Bars"
L["Minimap"] = "Minimap"
L["Chat"] = "Chat"
L["Nameplates"] = "Nameplates"
L["Tooltip"] = "Tooltip"
L["Bags"] = "Bags"
L["Character"] = "Character"
L["Quality of Life"] = "Quality of Life"
L["Media"] = "Media"
L["Skins"] = "Skins"
L["Combat Text"] = "Combat Text"
L["Info Bar"] = "Info Bar"
L["XP/Rep Bar"] = "XP/Rep Bar"
L["Party & Raid"] = "Party & Raid"
L["Cast Bars"] = "Cast Bars"
L["Buffs & Debuffs"] = "Buffs & Debuffs"
L["PvP Features"] = "PvP Features"
L["PvE Features"] = "PvE Features"

-- Setup Wizard
L["Setup"] = "Setup"
L["Welcome"] = "Welcome"
L["Select Language"] = "Select Language"
L["Choose your preferred language"] = "Choose your preferred language"
L["Continue"] = "Continue"

-- Setup Page 1 - Welcome
L["What is JugoUI?"] = "What is JugoUI?"
L["JugoUI is a complete UI replacement for World of Warcraft."] = "JugoUI is a complete UI replacement for World of Warcraft."
L["It replaces and improves Unit Frames, Action Bars, Nameplates, Chat, Tooltips and much more - all in a unified, modern design."] = "It replaces and improves Unit Frames, Action Bars, Nameplates, Chat, Tooltips and much more - all in a unified, modern design."
L["Click Next to begin setup"] = "Click Next to begin setup"
L["Player, Target, Focus, Party & Raid"] = "Player, Target, Focus, Party & Raid"
L["Styled Action Bars"] = "Styled Action Bars"
L["Custom Nameplates with HP & Cast"] = "Custom Nameplates with HP & Cast"
L["Chat & UI"] = "Chat & UI"
L["Minimap, Tooltip, Bags & more"] = "Minimap, Tooltip, Bags & more"
L["Damage & Healing Display"] = "Damage & Healing Display"

-- Setup Page 2 - Modules
L["Select Modules"] = "Select Modules"
L["Choose which modules you want to enable. All settings can be changed later."] = "Choose which modules you want to enable. All settings can be changed later."

-- Module Descriptions
L["Player, Target, Focus and Pet Frames with HP, Mana and Castbars"] = "Player, Target, Focus and Pet Frames with HP, Mana and Castbars"
L["Group and Raid Frames for Dungeons and Raids"] = "Group and Raid Frames for Dungeons and Raids"
L["Styled Action Bars in JugoUI Design"] = "Styled Action Bars in JugoUI Design"
L["Movable Castbars for all Units"] = "Movable Castbars for all Units"
L["Improved Buff/Debuff Display with Timer"] = "Improved Buff/Debuff Display with Timer"
L["Clean Minimap with Clock and Coordinates"] = "Clean Minimap with Clock and Coordinates"
L["Chat Improvements with Copy and URL Click"] = "Chat Improvements with Copy and URL Click"
L["Custom Nameplates with CC Tracking"] = "Custom Nameplates with CC Tracking"
L["Enhanced Tooltips with Item Level and Spec"] = "Enhanced Tooltips with Item Level and Spec"
L["All-in-One Bag with Sorting and Search"] = "All-in-One Bag with Sorting and Search"
L["Damage and Healing as Floating Text"] = "Damage and Healing as Floating Text"
L["TitanPanel-Style Bar with FPS, Latency, Gold"] = "TitanPanel-Style Bar with FPS, Latency, Gold"
L["Experience and Reputation Progress Display"] = "Experience and Reputation Progress Display"
L["Trinket Tracker, Interrupt Announces, Kill Alerts"] = "Trinket Tracker, Interrupt Announces, Kill Alerts"
L["Interrupt Rotation, Pull Timer, BRes Tracker"] = "Interrupt Rotation, Pull Timer, BRes Tracker"

-- Setup Page 3 - Appearance
L["Customize Appearance"] = "Customize Appearance"
L["Choose your preferred accent color for the UI"] = "Choose your preferred accent color for the UI"
L["Theme Color"] = "Theme Color"
L["UI Scale"] = "UI Scale"
L["UI scaling can be adjusted via WoW System Settings"] = "UI scaling can be adjusted via WoW System Settings"
L["ESC > System > Graphics > UI Scale"] = "ESC > System > Graphics > UI Scale"

-- Color Names
L["Emerald"] = "Emerald"
L["Sapphire"] = "Sapphire"
L["Ruby"] = "Ruby"
L["Amethyst"] = "Amethyst"
L["Gold"] = "Gold"
L["Frost"] = "Frost"
L["Silver"] = "Silver"
L["Copper"] = "Copper"

-- Setup Page 4 - QoL
L["Quality of Life Features"] = "Quality of Life Features"
L["Automation and improvements for everyday gameplay"] = "Automation and improvements for everyday gameplay"

-- QoL Feature Names
L["Auto Repair"] = "Auto Repair"
L["Auto Sell Junk"] = "Auto Sell Junk"
L["Fast Loot"] = "Fast Loot"
L["Auto Accept Resurrect"] = "Auto Accept Resurrect"
L["Max Camera Distance"] = "Max Camera Distance"
L["Achievement Screenshot"] = "Achievement Screenshot"
L["Hide Errors"] = "Hide Errors"
L["Auto Group Invite"] = "Auto Group Invite"

-- QoL Feature Descriptions
L["Automatically repair gear when visiting a vendor"] = "Automatically repair gear when visiting a vendor"
L["Automatically sell gray items to vendors"] = "Automatically sell gray items to vendors"
L["Significantly speed up the looting process"] = "Significantly speed up the looting process"
L["Accept resurrection requests automatically"] = "Accept resurrection requests automatically"
L["Allow zooming out to maximum camera distance"] = "Allow zooming out to maximum camera distance"
L["Automatically take a screenshot when earning achievements"] = "Automatically take a screenshot when earning achievements"
L["Hide annoying UI error messages"] = "Hide annoying UI error messages"
L["Automatically accept guild/friend invites"] = "Automatically accept guild/friend invites"

-- Setup Page 5 - Complete
L["Setup Complete!"] = "Setup Complete!"
L["Your UI has been configured and is ready to use."] = "Your UI has been configured and is ready to use."
L["Open settings via ESC Menu or Minimap Button."] = "Open settings via ESC Menu or Minimap Button."
L["What's Next?"] = "What's Next?"
L["All frames are freely movable (Shift+Drag or via Settings)"] = "All frames are freely movable (Shift+Drag or via Settings)"
L["Modules can be enabled or disabled at any time"] = "Modules can be enabled or disabled at any time"
L["Right-click on Minimap for quick settings"] = "Right-click on Minimap for quick settings"
L["All settings are saved per character"] = "All settings are saved per character"
L["Click Finish to reload and apply all settings"] = "Click Finish to reload and apply all settings"
L["JugoUI Setup Complete!"] = "JugoUI Setup Complete!"
L["The UI will now reload."] = "The UI will now reload."
L["Reload"] = "Reload"

-- Unit Frames
L["Player"] = "Player"
L["Target"] = "Target"
L["Target of Target"] = "Target of Target"
L["Focus"] = "Focus"
L["Focus Target"] = "Focus Target"
L["Pet"] = "Pet"
L["Party"] = "Party"
L["Raid"] = "Raid"
L["Boss"] = "Boss"
L["Arena"] = "Arena"
L["Health Bar"] = "Health Bar"
L["Power Bar"] = "Power Bar"
L["Cast Bar"] = "Cast Bar"
L["Buffs"] = "Buffs"
L["Debuffs"] = "Debuffs"
L["Class Colors"] = "Class Colors"
L["Smooth Bars"] = "Smooth Bars"
L["Show Power Text"] = "Show Power Text"
L["Show Health Text"] = "Show Health Text"
L["Show Percentage"] = "Show Percentage"

-- Action Bars
L["Main Bar"] = "Main Bar"
L["Bottom Left Bar"] = "Bottom Left Bar"
L["Bottom Right Bar"] = "Bottom Right Bar"
L["Right Bar 1"] = "Right Bar 1"
L["Right Bar 2"] = "Right Bar 2"
L["Pet Bar"] = "Pet Bar"
L["Stance Bar"] = "Stance Bar"
L["Button Size"] = "Button Size"
L["Button Spacing"] = "Button Spacing"
L["Buttons Per Row"] = "Buttons Per Row"
L["Show Hotkeys"] = "Show Hotkeys"
L["Show Macro Names"] = "Show Macro Names"
L["Show Empty Buttons"] = "Show Empty Buttons"
L["Fade When Not In Combat"] = "Fade When Not In Combat"

-- Minimap
L["Square Minimap"] = "Square Minimap"
L["Hide Minimap Border"] = "Hide Minimap Border"
L["Hide Zone Text"] = "Hide Zone Text"
L["Hide Clock"] = "Hide Clock"
L["Minimap Scale"] = "Minimap Scale"
L["Move Minimap Buttons"] = "Move Minimap Buttons"

-- Chat
L["Chat Frame"] = "Chat Frame"
L["Chat Tabs"] = "Chat Tabs"
L["Copy Chat"] = "Copy Chat"
L["URL Links"] = "URL Links"
L["Class Colored Names"] = "Class Colored Names"
L["Short Channel Names"] = "Short Channel Names"
L["Hide Chat Buttons"] = "Hide Chat Buttons"
L["Chat Font Size"] = "Chat Font Size"
L["Chat Fade Time"] = "Chat Fade Time"

-- Nameplates
L["Enemy Nameplates"] = "Enemy Nameplates"
L["Friendly Nameplates"] = "Friendly Nameplates"
L["Personal Resource Display"] = "Personal Resource Display"
L["Nameplate Width"] = "Nameplate Width"
L["Nameplate Height"] = "Nameplate Height"
L["Show Threat Colors"] = "Show Threat Colors"
L["Show Cast Bar"] = "Show Cast Bar"
L["Show Target Indicator"] = "Show Target Indicator"

-- Tooltip
L["Tooltip Scale"] = "Tooltip Scale"
L["Anchor to Cursor"] = "Anchor to Cursor"
L["Show Item Level"] = "Show Item Level"
L["Show Spec Info"] = "Show Spec Info"
L["Show Guild Rank"] = "Show Guild Rank"
L["Show Target of Target"] = "Show Target of Target"
L["Hide in Combat"] = "Hide in Combat"

-- Bags
L["Bag Size"] = "Bag Size"
L["Items Per Row"] = "Items Per Row"
L["Sort Bags"] = "Sort Bags"
L["Combine Bags"] = "Combine Bags"
L["Show Bind Type"] = "Show Bind Type"
L["Show Junk Icon"] = "Show Junk Icon"

-- Messages
L["Settings saved."] = "Settings saved."
L["Settings reset to defaults."] = "Settings reset to defaults."
L["Module enabled: %s"] = "Module enabled: %s"
L["Module disabled: %s"] = "Module disabled: %s"
L["Type /jugo to open settings."] = "Type /jugo to open settings."
L["Welcome to JugoUI!"] = "Welcome to JugoUI!"

-- Set English as default active language
for key, value in pairs(L) do
    JugoUI.L[key] = value
end

-- Language switching function
function JugoUI.SetLanguage(langCode)
    local locale = JugoUI.Locales[langCode]
    if not locale then
        locale = JugoUI.Locales["enUS"]  -- Fallback to English
    end

    -- Copy all translations to active L table
    for key, value in pairs(JugoUI.Locales["enUS"]) do
        JugoUI.L[key] = locale[key] or value  -- Use translation or fallback to English
    end

    -- Store selected language
    JugoUI.currentLanguage = langCode
end
