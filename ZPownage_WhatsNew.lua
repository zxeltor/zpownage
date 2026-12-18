local _, ns = ...

---- "What's New" feature release popup dialog (account-wide, returning users only).

-- Bump this version string only on major/feature releases that should trigger the popup.
-- Bugfix or WoW-patch-only releases can leave this unchanged so users aren't nagged.
ns.WHATS_NEW_VERSION = "3.0.0"

local ZP_WHATS_NEW_DISPLAY_NAME = "ZPownage-Forever"
local ZP_WHATS_NEW_WIDTH = 520
local ZP_WHATS_NEW_HEIGHT = 460

local ZP_WHATS_NEW_INTRO = "ZPownage-Forever has been updated to v" .. ns.WHATS_NEW_VERSION .. " with a major overhaul! Here's what's new:"

local ZP_WHATS_NEW_HIGHLIGHTS = {
    {
        title = "New Standalone Settings Window",
        detail = "Type /zp anytime to open the new movable, tabbed Settings window with a live sound and banner previewer."
    },
    {
        title = "Account-Wide Settings",
        detail = "Your preferences are now shared across all characters by default, with an optional per-character override in the General tab."
    },
    {
        title = "Animated & Draggable Banners",
        detail = "Tier-colored pop-in animations, customizable font size and duration, draggable banner positioning (/zp move), and an audio channel selector (Master, SFX, Dialog, Ambience)."
    },
    {
        title = "Optional Mini Streak HUD",
        detail = "Track your current kill streak, personal best, and multi-kill countdown timer with a compact movable HUD (/zp hud)."
    },
    {
        title = "Personal Records & Session Stats",
        detail = "Track all-time and session stats (/zp stats) and celebrate new records with a \"NEW PERSONAL BEST!\" banner."
    },
    {
        title = "Granular Content & Event Filters",
        detail = "Independently toggle Battlegrounds, Arenas, Dungeons/Delves, Raids, and Open World, plus mute individual announcement types."
    },
    {
        title = "Kill Tracking Controls & Bug Fixes",
        detail = "Configurable multi-kill window (2s-8s), optional zone-change streak persistence, plus fixes for multi-kill counts, Ultra/Monster tier order, and banner layering."
    }
}

local WINDOW_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
}

local CARD_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 }
}

local _zp_whatsNewFrame = nil
local _zp_whatsNewDisableCheckbox = nil
local _zp_whatsNewScrollFrame = nil
local _zp_isSyncingWhatsNewCheckbox = false
local _zp_hasCheckedWhatsNewThisSession = false
local _zp_combatDeferFrame = nil

local function _zpCreateWhatsNewFrame()
    local frame = CreateFrame("Frame", "ZPownageWhatsNewFrame", UIParent, "BackdropTemplate")
    frame:SetSize(ZP_WHATS_NEW_WIDTH, ZP_WHATS_NEW_HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    frame:SetFrameStrata("DIALOG")
    frame:SetFrameLevel(120)
    frame:SetBackdrop(WINDOW_BACKDROP)
    frame:SetBackdropColor(0.06, 0.06, 0.08, 0.96)
    frame:SetBackdropBorderColor(0.40, 0.40, 0.45, 0.95)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)

    if type(UISpecialFrames) == "table" then
        local exists = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "ZPownageWhatsNewFrame" then
                exists = true
                break
            end
        end
        if not exists then
            table.insert(UISpecialFrames, "ZPownageWhatsNewFrame")
        end
    end

    -- Header icon
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(32, 32)
    icon:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -14)
    icon:SetTexture(ns.ADDON_ICON_PATH)

    -- Header title
    local title = frame:CreateFontString(nil, "OVERLAY")
    title:SetFont(ns.GetBaseFontPath(), 20, "THICKOUTLINE")
    title:SetShadowOffset(2, -2)
    title:SetShadowColor(0, 0, 0, 0.9)
    title:SetTextColor(0.20, 1.00, 0.20, 1)
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 1)
    title:SetText("What's New in " .. ZP_WHATS_NEW_DISPLAY_NAME)

    -- Version subtitle
    local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    subtitle:SetTextColor(1.00, 0.82, 0.00, 1)
    subtitle:SetText("Version " .. ns.WHATS_NEW_VERSION)

    -- Close (X) button
    local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)

    -- Header divider
    local topDivider = frame:CreateTexture(nil, "ARTWORK")
    topDivider:SetColorTexture(0.30, 0.30, 0.36, 0.85)
    topDivider:SetHeight(1)
    topDivider:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -56)
    topDivider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, -56)

    -- Intro text
    local intro = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    intro:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -66)
    intro:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -18, -66)
    intro:SetJustifyH("LEFT")
    intro:SetWordWrap(true)
    intro:SetText(ZP_WHATS_NEW_INTRO)

    -- Scrollable highlights card
    local card = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    card:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -98)
    card:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 72)
    card:SetBackdrop(CARD_BACKDROP)
    card:SetBackdropColor(0.11, 0.11, 0.14, 0.92)
    card:SetBackdropBorderColor(0.28, 0.28, 0.34, 0.90)

    local scrollFrame = CreateFrame("ScrollFrame", "ZPownageWhatsNewScrollFrame", card, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -10)
    scrollFrame:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -28, 10)
    _zp_whatsNewScrollFrame = scrollFrame

    local contentWidth = ZP_WHATS_NEW_WIDTH - 32 - 38
    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetWidth(contentWidth)
    scrollFrame:SetScrollChild(content)

    local cursorY = -2
    for _, item in ipairs(ZP_WHATS_NEW_HIGHLIGHTS) do
        local heading = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        heading:SetPoint("TOPLEFT", content, "TOPLEFT", 2, cursorY)
        heading:SetWidth(contentWidth - 6)
        heading:SetJustifyH("LEFT")
        heading:SetWordWrap(true)
        heading:SetText("|cff33ff33•|r " .. item.title)
        local headingHeight = math.max(14, heading:GetStringHeight())
        cursorY = cursorY - headingHeight - 3

        local detail = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        detail:SetPoint("TOPLEFT", content, "TOPLEFT", 14, cursorY)
        detail:SetWidth(contentWidth - 18)
        detail:SetJustifyH("LEFT")
        detail:SetWordWrap(true)
        detail:SetTextColor(0.84, 0.84, 0.88, 1)
        detail:SetText(item.detail)
        local detailHeight = math.max(14, detail:GetStringHeight())
        cursorY = cursorY - detailHeight - 10
    end

    content:SetHeight(math.max(200, math.abs(cursorY) + 6))

    -- Footer divider
    local bottomDivider = frame:CreateTexture(nil, "ARTWORK")
    bottomDivider:SetColorTexture(0.30, 0.30, 0.36, 0.85)
    bottomDivider:SetHeight(1)
    bottomDivider:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 62)
    bottomDivider:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -14, 62)

    -- Permanent opt-out checkbox
    local disableCb = CreateFrame("CheckButton", "_zp_checkWhatsNewDisablePopups", frame, "UICheckButtonTemplate")
    disableCb:SetSize(24, 24)
    disableCb:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 20)
    local disableCbText = disableCb.Text or _G["_zp_checkWhatsNewDisablePopupsText"]
    if disableCbText then
        disableCbText:SetText("Don't show update popups again")
        disableCbText:SetFontObject("GameFontHighlightSmall")
        disableCbText:SetTextColor(0.82, 0.82, 0.86, 1)
    end
    disableCb:SetScript("OnClick", function(self)
        if _zp_isSyncingWhatsNewCheckbox then return end
        local isChecked = self:GetChecked() and true or false
        ns.SetUpdatePopupsDisabled(isChecked)
        if ns.RefreshSettingsUI then
            ns.RefreshSettingsUI()
        end
    end)
    _zp_whatsNewDisableCheckbox = disableCb

    -- Got It (Dismiss) button
    local dismissBtn = CreateFrame("Button", "_zp_btnWhatsNewDismiss", frame, "UIPanelButtonTemplate")
    dismissBtn:SetSize(92, 26)
    dismissBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 19)
    dismissBtn:SetText("Got It")
    dismissBtn:SetScript("OnClick", function()
        frame:Hide()
    end)

    -- Open Settings button
    local openSettingsBtn = CreateFrame("Button", "_zp_btnWhatsNewOpenSettings", frame, "UIPanelButtonTemplate")
    openSettingsBtn:SetSize(130, 26)
    openSettingsBtn:SetPoint("RIGHT", dismissBtn, "LEFT", -8, 0)
    openSettingsBtn:SetText("Open Settings")
    openSettingsBtn:SetScript("OnClick", function()
        frame:Hide()
        if ns.ToggleSettingsWindow then
            ns.ToggleSettingsWindow(true)
        elseif Settings and Settings.OpenToCategory then
            Settings.OpenToCategory(ns.settingsPanelID)
        end
    end)

    frame:Hide()

    -- Mark this release as seen whenever the popup is closed (Got It, Open Settings, X, or Esc)
    frame:SetScript("OnHide", function()
        ns.MarkWhatsNewSeen()
    end)

    return frame
end

function ns.RefreshWhatsNewUI()
    if not _zp_whatsNewDisableCheckbox then return end
    _zp_isSyncingWhatsNewCheckbox = true
    _zp_whatsNewDisableCheckbox:SetChecked(ns.IsUpdatePopupsDisabled())
    _zp_isSyncingWhatsNewCheckbox = false
end

function ns.ShowWhatsNewPopup()
    if not _zp_whatsNewFrame then
        _zp_whatsNewFrame = _zpCreateWhatsNewFrame()
    end
    ns.RefreshWhatsNewUI()
    if _zp_whatsNewScrollFrame then
        _zp_whatsNewScrollFrame:SetVerticalScroll(0)
    end
    _zp_whatsNewFrame:Show()
end

function ns.MaybeShowWhatsNewPopupOnLogin()
    if _zp_hasCheckedWhatsNewThisSession then return end
    _zp_hasCheckedWhatsNewThisSession = true

    if not ns.ShouldShowWhatsNewPopup() then return end

    C_Timer.After(3.0, function()
        if not ns.ShouldShowWhatsNewPopup() then return end

        if InCombatLockdown and InCombatLockdown() then
            if not _zp_combatDeferFrame then
                _zp_combatDeferFrame = CreateFrame("Frame")
            end
            _zp_combatDeferFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
            _zp_combatDeferFrame:SetScript("OnEvent", function(self)
                self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                self:SetScript("OnEvent", nil)
                if ns.ShouldShowWhatsNewPopup() then
                    ns.ShowWhatsNewPopup()
                end
            end)
        else
            ns.ShowWhatsNewPopup()
        end
    end)
end
