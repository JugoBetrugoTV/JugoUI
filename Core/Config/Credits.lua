-- JugoUI Config -- panels: credits
-- Each panel is a builder function; see Kit.lua for the widgets it can use.

local ADDON_NAME, JugoUI = ...
local Config = JugoUI.Config

Config:RegisterPanel("credits", function(P)
    P.accordion = false
    local D = JugoUI.Design
    local FONT = D.font.normal
    local function Hex(r, g, b) return string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255) end
    local function Box(parent, w, h, border, fill)
        local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        box:SetSize(w, h)
        box:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = JugoUI.Px(1) })
        box:SetBackdropColor(fill[1], fill[2], fill[3], fill[4])
        box:SetBackdropBorderColor(border[1], border[2], border[3], border[4])
        return box
    end
    local function Text(parent, size, flags, text, point, x, y)
        local fs = parent:CreateFontString(nil, "OVERLAY")
        fs:SetFont(FONT, size, flags)
        fs:SetPoint(point, x, y)
        fs:SetText(text)
        return fs
    end

    -- logo with a pulsing border glow
    P:Custom(96, function(row, width)
        local r, g, b = Config.GetTheme()
        local logo = Box(row, 320, 70, { r, g, b, 0.8 }, { 0.02, 0.02, 0.04, 0.9 })
        logo:SetBackdrop({ bgFile = D.WHITE, edgeFile = D.WHITE, edgeSize = 2 })
        logo:SetBackdropColor(0.02, 0.02, 0.04, 0.9)
        logo:SetBackdropBorderColor(r, g, b, 0.8)
        logo:SetPoint("TOP", 0, -10)

        local glow = CreateFrame("Frame", nil, logo, "BackdropTemplate")
        glow:SetPoint("TOPLEFT", -3, 3)
        glow:SetPoint("BOTTOMRIGHT", 3, -3)
        glow:SetBackdrop({ edgeFile = D.WHITE, edgeSize = 2 })
        glow:SetBackdropBorderColor(r, g, b, 0.3)
        glow:SetFrameLevel(math.max(0, logo:GetFrameLevel() - 1))
        local pulse = glow:CreateAnimationGroup()
        for order, span in ipairs({ { 0.2, 0.6 }, { 0.6, 0.2 } }) do
            local a = pulse:CreateAnimation("Alpha")
            a:SetFromAlpha(span[1])
            a:SetToAlpha(span[2])
            a:SetDuration(2)
            a:SetSmoothing("IN_OUT")
            a:SetOrder(order)
        end
        pulse:SetLooping("REPEAT")
        pulse:Play()

        local title = Text(logo, 32, "OUTLINE", string.format("%sJugo|r|cffffffffUI|r |cffb3b3bcv%s|r", Hex(r, g, b), JugoUI.VERSION or "1.0.0"), "CENTER", 0, 8)
        title:SetFont("Fonts/MORPHEUS.TTF", 32, "OUTLINE")
        Text(logo, 10, "", "|cffb3b3bcModern • Minimal • Powerful|r", "BOTTOM", 0, 8)
    end)

    P:Custom(110, function(row, width)
        local r, g, b = Config.GetTheme()
        local desc = Text(row, 11, "", "|cffbbbbbbA comprehensive UI overhaul designed for World of Warcraft.\nClean, minimal, and highly customizable.|r", "TOP", 0, -2)
        desc:SetWidth(480)
        desc:SetJustifyH("CENTER")

        local access = Box(row, 400, 32, { r, g, b, 0.5 }, { r * 0.15, g * 0.15, b * 0.15, 0.8 })
        access:SetPoint("TOP", 0, -40)
        Text(access, 10, "", "|cffffffffAccess:|r |cffb3b3bcPress |cffffcc00ESC|r |cffb3b3bc> |cff00cc66JugoUI|r |cffb3b3bcor click |cff00cc66Minimap|r", "CENTER", 0, 0)
    end)

    P:Custom(110, function(row)
        local r, g, b = Config.GetTheme()
        local box = Box(row, 500, 95, { 0.15, 0.15, 0.2, 1 }, { 0.03, 0.03, 0.05, 0.8 })
        box:SetPoint("TOP", 0, -4)
        Text(box, 11, "OUTLINE", Hex(r, g, b) .. "Key Features|r", "TOP", 0, -8)
        local features = {
            { "Custom Unit Frames with threat display", "Stylish Nameplates with DoT tracking" },
            { "PvP Trinket & Interrupt Tracker", "Bag skinning with item level display" },
            { "Modern Chat with URL links & copy", "Quality of Life improvements" },
        }
        for i, pair in ipairs(features) do
            for col = 1, 2 do
                local fs = Text(box, 9, "", "|cff88ff88✓|r " .. pair[col], "TOPLEFT", col == 1 and 20 or 265, -25 - (i - 1) * 16)
                fs:SetTextColor(0.85, 0.85, 0.85)
            end
        end
    end)

    -- changelog: scrolls through everything, newest first
    P:Custom(200, function(row)
        local r, g, b = Config.GetTheme()
        local box = Box(row, 500, 190, { 0.15, 0.15, 0.2, 1 }, { 0.03, 0.03, 0.05, 0.8 })
        box:SetPoint("TOP", 0, -4)
        Text(box, 11, "OUTLINE", Hex(r, g, b) .. "Changelog|r", "TOP", 0, -8)

        local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 10, -28)
        scroll:SetPoint("BOTTOMRIGHT", -28, 8)
        local child = CreateFrame("Frame", nil, scroll)
        child:SetWidth(450)
        scroll:SetScrollChild(child)

        local y = 0
        for _, entry in ipairs(Config.CHANGELOG or {}) do
            if entry[1] ~= "" then
                local line = child:CreateFontString(nil, "OVERLAY")
                line:SetFont(FONT, entry[2] and 10 or 9, entry[2] and "OUTLINE" or "")
                line:SetPoint("TOPLEFT", 5, -y)
                line:SetWidth(430)
                line:SetJustifyH("LEFT")
                line:SetText(entry[1])
                line:SetTextColor(0.8, 0.8, 0.8)
            end
            y = y + (entry[2] and 16 or 13)
        end
        child:SetHeight(math.max(1, y + 8))
    end, "Changelog")

    -- credits and links
    P:Custom(104, function(row)
        local r, g, b = Config.GetTheme()
        local box = Box(row, 500, 90, { 0.15, 0.15, 0.2, 1 }, { 0.03, 0.03, 0.05, 0.8 })
        box:SetPoint("TOP", 0, -4)
        Text(box, 11, "OUTLINE", Hex(r, g, b) .. "Credits & Connect|r", "TOP", 0, -8)
        Text(box, 10, "", "|cffffcc00Created by:|r |cffffffffJugoBetrugoTV|r (aka |cffaa88ffNovi|r)", "TOP", 0, -28)

        local function Link(x, color, label, url, textColor)
            local btn = CreateFrame("Button", nil, box)
            btn:SetSize(130, 20)
            btn:SetPoint("TOPLEFT", x, -48)
            local icon = btn:CreateTexture(nil, "ARTWORK")
            icon:SetSize(12, 12)
            icon:SetPoint("LEFT", 0, 0)
            icon:SetTexture(D.WHITE)
            icon:SetVertexColor(unpack(color))
            local text = Text(btn, 9, "", textColor .. label .. "|r", "LEFT", 17, 0)
            btn:SetScript("OnEnter", function()
                text:SetText("|cffffffffClick to copy!|r")
                GameTooltip:SetOwner(btn, "ANCHOR_TOP")
                GameTooltip:SetText(url, 1, 1, 1)
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function()
                text:SetText(textColor .. label .. "|r")
                GameTooltip:Hide()
            end)
            btn:SetScript("OnClick", function()
                if ChatFrame1EditBox then
                    ChatFrame1EditBox:Show()
                    ChatFrame1EditBox:SetText(url)
                    ChatFrame1EditBox:HighlightText()
                    ChatFrame1EditBox:SetFocus()
                end
                JugoUI.Util.Print("Link copied to chat: " .. url)
            end)
        end
        Link(60, { 0.57, 0.27, 1, 1 }, "Twitch.tv/Novi_Live", "https://twitch.tv/Novi_Live", "|cff9146ff")
        Link(200, { 0.35, 0.4, 0.95, 1 }, "Discord.gg/rv2BsbE", "https://discord.gg/rv2BsbE", "|cff5865f2")
        Text(box, 8, "", "|cff555555Libraries: Ace3, LibSharedMedia, LibDBIcon|r", "BOTTOM", 0, 8)
    end)

    P:Custom(48, function(row)
        local r, g, b = Config.GetTheme()
        local box = Box(row, 280, 32, { r, g, b, 0.6 }, { r * 0.2, g * 0.2, b * 0.2, 0.9 })
        box:SetPoint("TOP", 0, -6)
        Text(box, 12, "OUTLINE", string.format("%sThank you for using JugoUI!|r |cffff6699<3|r", Hex(r, g, b)), "CENTER", 0, 0)
    end)
end)
