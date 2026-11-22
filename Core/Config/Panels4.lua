-- JugoUI Config -- panel: visibility rules (when is which element shown)
-- Each panel is a builder function; see Kit.lua for the widgets it can use.

local ADDON_NAME, JugoUI = ...
local Config = JugoUI.Config

local function Refresh()
    if JugoUI.Visibility then JugoUI.Visibility:Refresh() end
end

Config:RegisterPanel("visibility", function(P)
    local Vis = JugoUI.Visibility

    P:Header("Sichtbarkeitsregeln")
    P:Desc("Für jedes Element legst du fest, wann es zu sehen ist. Sonst wird es ausgeblendet (nur die Durchsichtigkeit ändert sich: das geht auch im Kampf, nichts wird verschoben).")
    for _, element in ipairs(Vis.elements) do
        P:Dropdown(element.name, "visibility", element.key, Vis.CHOICES, "always", Refresh)
    end

    P:Header("Verhalten")
    P:Slider("Durchsichtigkeit im ausgeblendeten Zustand (%)", "visibility", "hiddenAlpha", 0, 50, 5, 0, Refresh)
    P:Slider("Überblendzeit (Sekunden)", "visibility", "fade", 0, 1, 0.05, 0.2, Refresh)
    P:Toggle("Bei Mausberührung einblenden", "visibility", "mouseover", true,
        "Ein ausgeblendetes Element erscheint, solange die Maus darüber ist (nicht bei Elementen ohne Mausfläche, z. B. Buff-Reihen).", Refresh)
end)
