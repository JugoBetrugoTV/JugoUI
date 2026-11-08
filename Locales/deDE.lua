-- JugoUI strings: English source text -> German.
-- A few texts of the addon (tooltips of the XP bar, minimap and item tooltips, mover
-- labels ...) are written in English; with the German interface JugoUI.T() returns these.

local ADDON_NAME, JugoUI = ...

JugoUI.Locale.Register("de", {
    [" |cff0066ff(+%s rested)|r"] = " |cff0066ff(+%s ausgeruht)|r",
    [" |cffff0000<YOU>|r"] = " |cffff0000<DU>|r",
    ["%s - Renown %d (%d / %d)"] = "%s - Ruhm %d (%d / %d)",
    ["(Resize: Bottom-Right)"] = "(Größe: unten rechts)",
    ["BUFFS\n(Resize: Bottom-Right)"] = "BUFFS\n(Größe: unten rechts)",
    ["Ctrl+Scroll to resize width"] = "Strg+Scrollen ändert die Breite",
    ["DEBUFFS\n(Resize: Bottom-Right)"] = "DEBUFFS\n(Größe: unten rechts)",
    ["Drag to move"] = "Ziehen zum Verschieben",
    ["Experience:"] = "Erfahrung:",
    ["Faction:"] = "Fraktion:",
    ["Item Level: |cff00ff00%d|r"] = "Gegenstandsstufe: |cff00ff00%d|r",
    ["Level:"] = "Stufe:",
    ["Lock All"] = "Alle sperren",
    ["M+ Rating: %s%d|r"] = "M+-Wertung: %s%d|r",
    ["Maximum level reached!"] = "Maximalstufe erreicht!",
    ["No faction watched"] = "Keine Fraktion beobachtet",
    ["Progress:"] = "Fortschritt:",
    ["Remaining:"] = "Verbleibend:",
    ["Rested XP:"] = "Ausgeruhte EP:",
    ["Search settings..."] = "Einstellungen suchen...",
    ["Shift+Drag to move"] = "Shift+Ziehen zum Verschieben",
    ["Shift+Scroll to scale"] = "Shift+Scrollen zum Skalieren",
    ["Spec: |cff00ff00%s|r"] = "Spezialisierung: |cff00ff00%s|r",
    ["Standing:"] = "Ruf:",
    ["Target: %s%s|r"] = "Ziel: %s%s|r",
    ["Unlock All"] = "Alle entsperren",
    ["|cff00ff00Item Level:|r %d"] = "|cff00ff00Gegenstandsstufe:|r %d",
    ["|cff888888Click to open World Map|r"] = "|cff888888Klicken öffnet die Weltkarte|r",
    ["|cff888888Shift+Drag minimap to move|r"] = "|cff888888Shift+Ziehen verschiebt die Minimap|r",
    ["|cffeda55fDrag:|r Move Button"] = "|cffeda55fZiehen:|r Button verschieben",
    ["|cffeda55fLeft-Click:|r Open Settings"] = "|cffeda55fLinksklick:|r Einstellungen öffnen",
    ["|cffffffffDate:|r "] = "|cffffffffDatum:|r ",
    ["|cffffffffReal Time:|r "] = "|cffffffffEchtzeit:|r ",
})
