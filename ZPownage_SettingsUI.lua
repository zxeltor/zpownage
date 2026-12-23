local _, ns = ...

---- Standalone movable settings window, reusable UI layout helpers, and Blizzard AddOns launcher panel.

ns.settingsPanelID = 0

local ZP_PANEL_DISPLAY_NAME = "ZPownage"
local ZP_WINDOW_WIDTH = 600
local ZP_WINDOW_HEIGHT = 490
local ZP_CONTENT_WIDTH = 540

local _zp_isSettingsInitialized = false
local _zp_isRefreshingUI = false
local _zp_settingsWindow = nil
local _zp_unlockBannerButton = nil
local _zp_statsRefreshFn = nil
local _zp_selectTabFn = nil
local _zp_uiRefreshFns = {}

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

local TAB_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 }
}

--------------------------------------------------------------------------------
-- Reusable UI Widget & Vertical-Flow Layout Helpers
--------------------------------------------------------------------------------

local function _zpCreateSliderWidget(name, parent, width, minVal, maxVal, step, lowText, highText)
    local slider = CreateFrame("Slider", name, parent, "BackdropTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(width, 16)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true,
        tileSize = 8,
        edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 }
    })
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")

    slider.Label = slider:CreateFontString(name .. "_Label", "OVERLAY", "GameFontNormal")
    slider.Label:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 4)

    slider.Low = slider:CreateFontString(name .. "_Low", "OVERLAY", "GameFontHighlightSmall")
    slider.Low:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -2)
    slider.Low:SetText(lowText)

    slider.High = slider:CreateFontString(name .. "_High", "OVERLAY", "GameFontHighlightSmall")
    slider.High:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", 0, -2)
    slider.High:SetText(highText)

    return slider
end

local function _zpCreateLayoutBuilder(parent, width, padX, padY)
    local layout = {
        parent = parent,
        width = width,
        padX = padX or 0,
        cursorY = -(padY or 0)
    }

    function layout:GetInnerWidth()
        return self.width - (self.padX * 2)
    end

    function layout:GetUsedHeight()
        return math.abs(self.cursorY)
    end

    function layout:AddSpacer(px)
        self.cursorY = self.cursorY - (px or 8)
    end

    function layout:AddText(text, fontTemplate, r, g, b, spacingAfter)
        local fs = self.parent:CreateFontString(nil, "OVERLAY", fontTemplate or "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.padX, self.cursorY)
        fs:SetWidth(self:GetInnerWidth())
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        if r and g and b then
            fs:SetTextColor(r, g, b, 1)
        end
        fs:SetText(text)

        local h = fs:GetStringHeight()
        if not h or h < 12 then
            h = 14
        end
        self.cursorY = self.cursorY - h - (spacingAfter or 6)
        return fs
    end

    function layout:AddCheckbox(name, label, checked, onClick)
        local cb = CreateFrame("CheckButton", name, self.parent, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.padX - 2, self.cursorY)
        cb:SetChecked(checked and true or false)
        local textObj = cb.Text or _G[cb:GetName() .. "Text"]
        if textObj then
            textObj:SetText(label)
        end
        cb:SetScript("OnClick", function(btn)
            if onClick then
                onClick(btn, btn:GetChecked())
            end
        end)
        self.cursorY = self.cursorY - 28
        return cb
    end

    function layout:AddCheckboxGrid(items, columns)
        local cols = columns or 2
        local colWidth = math.floor(self:GetInnerWidth() / cols)
        local rowHeight = 28
        local created = {}

        for idx, spec in ipairs(items) do
            local colIdx = (idx - 1) % cols
            local rowIdx = math.floor((idx - 1) / cols)
            local xPos = self.padX - 2 + (colIdx * colWidth)
            local yPos = self.cursorY - (rowIdx * rowHeight)

            local cb = CreateFrame("CheckButton", spec.name, self.parent, "UICheckButtonTemplate")
            cb:SetPoint("TOPLEFT", self.parent, "TOPLEFT", xPos, yPos)
            cb:SetChecked(spec.checked and true or false)
            local textObj = cb.Text or _G[cb:GetName() .. "Text"]
            if textObj then
                textObj:SetText(spec.label)
            end
            cb:SetScript("OnClick", function(btn)
                if spec.onClick then
                    spec.onClick(btn, btn:GetChecked())
                end
            end)
            created[spec.key or idx] = cb
        end

        local numRows = math.ceil(#items / cols)
        self.cursorY = self.cursorY - (numRows * rowHeight) - 4
        return created
    end

    function layout:AddButtonRow(buttons, rowHeight)
        local height = rowHeight or 26
        local xOffset = self.padX
        local created = {}

        for _, spec in ipairs(buttons) do
            local btn = CreateFrame("Button", spec.name, self.parent, "UIPanelButtonTemplate")
            local w = spec.width or 110
            local h = spec.height or height
            btn:SetSize(w, h)
            btn:SetPoint("TOPLEFT", self.parent, "TOPLEFT", xOffset, self.cursorY)
            btn:SetText(spec.text or "")
            if spec.onClick then
                btn:SetScript("OnClick", spec.onClick)
            end
            table.insert(created, btn)
            xOffset = xOffset + w + (spec.gap or 10)
        end

        self.cursorY = self.cursorY - height - 8
        return created
    end

    function layout:AddSliderPair(leftSpec, rightSpec)
        local innerW = self:GetInnerWidth()
        local gap = 28
        local sliderW = math.floor((innerW - gap) / 2)

        -- Space for the top label above the slider bar
        self.cursorY = self.cursorY - 18

        local function buildOne(spec, xPos)
            local slider = _zpCreateSliderWidget(
                spec.name,
                self.parent,
                sliderW,
                spec.minVal,
                spec.maxVal,
                spec.step,
                spec.lowText,
                spec.highText
            )
            slider:SetPoint("TOPLEFT", self.parent, "TOPLEFT", xPos, self.cursorY)
            slider:SetValue(spec.initialValue)
            slider.Label:SetText(spec.formatLabel(spec.initialValue))
            slider:SetScript("OnValueChanged", function(s, value)
                if _zp_isRefreshingUI then
                    s.Label:SetText(spec.formatLabel(value))
                    return
                end
                local applied = spec.onValueChanged(value)
                s.Label:SetText(spec.formatLabel(applied))
            end)
            return slider
        end

        local leftSlider = buildOne(leftSpec, self.padX)
        local rightSlider = nil
        if rightSpec then
            rightSlider = buildOne(rightSpec, self.padX + sliderW + gap)
        end

        self.cursorY = self.cursorY - 38
        return leftSlider, rightSlider
    end

    function layout:AddDropdownRow(name, labelText, options, getSelected, onSelect, config)
        config = config or {}
        local rowHeight = 30
        local labelOffset = config.labelOffset or 135
        local dropdownWidth = config.dropdownWidth or 160

        local selectableOptions = {}
        local labelByValue = {}
        for _, opt in ipairs(options) do
            if type(opt) == "table" then
                if not opt.isTitle then
                    table.insert(selectableOptions, opt)
                    labelByValue[opt.value] = opt.label or tostring(opt.value)
                end
            else
                table.insert(selectableOptions, { value = opt, label = tostring(opt) })
                labelByValue[opt] = tostring(opt)
            end
        end

        local function getDisplayLabel(val)
            return labelByValue[val] or tostring(val or "")
        end

        local label = self.parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.padX, self.cursorY - 6)
        label:SetText(labelText)

        local ok, dropdown = pcall(CreateFrame, "DropdownButton", name, self.parent, "WowStyle1DropdownTemplate")
        if ok and dropdown and dropdown.SetupMenu then
            dropdown:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.padX + labelOffset, self.cursorY)
            dropdown:SetWidth(dropdownWidth)
            dropdown:SetDefaultText(getDisplayLabel(getSelected()))
            dropdown:SetupMenu(function(_, rootDescription)
                for _, opt in ipairs(options) do
                    if type(opt) == "table" and opt.isTitle then
                        if rootDescription.CreateTitle then
                            rootDescription:CreateTitle(opt.label)
                        end
                    else
                        local optValue = type(opt) == "table" and opt.value or opt
                        local optLabel = type(opt) == "table" and (opt.label or tostring(opt.value)) or tostring(opt)
                        rootDescription:CreateRadio(
                            optLabel,
                            function() return getSelected() == optValue end,
                            function()
                                onSelect(optValue, opt)
                            end
                        )
                    end
                end
            end)
        else
            dropdown = CreateFrame("Button", name .. "_Fallback", self.parent, "UIPanelButtonTemplate")
            dropdown:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.padX + labelOffset, self.cursorY)
            dropdown:SetSize(dropdownWidth, 26)
            dropdown:SetText(getDisplayLabel(getSelected()))
            dropdown:SetScript("OnClick", function(btn)
                if #selectableOptions == 0 then return end
                local current = getSelected()
                local currentIdx = 1
                for i, opt in ipairs(selectableOptions) do
                    if opt.value == current then
                        currentIdx = i
                        break
                    end
                end
                local nextOpt = selectableOptions[(currentIdx % #selectableOptions) + 1]
                onSelect(nextOpt.value, nextOpt)
                btn:SetText(nextOpt.label)
            end)
        end

        function dropdown:SyncSelection()
            local displayText = getDisplayLabel(getSelected())
            if self.SetDefaultText then
                self:SetDefaultText(displayText)
            end
            if self.GenerateMenu then
                self:GenerateMenu()
            elseif self.SetText then
                self:SetText(displayText)
            end
        end

        if config.buttons then
            local xOffset = self.padX + labelOffset + dropdownWidth + 10
            for _, spec in ipairs(config.buttons) do
                local btn = CreateFrame("Button", spec.name, self.parent, "UIPanelButtonTemplate")
                local w = spec.width or 90
                local h = spec.height or 26
                btn:SetSize(w, h)
                btn:SetPoint("TOPLEFT", self.parent, "TOPLEFT", xOffset, self.cursorY)
                btn:SetText(spec.text or "")
                if spec.onClick then
                    btn:SetScript("OnClick", spec.onClick)
                end
                xOffset = xOffset + w + (spec.gap or 8)
            end
        end

        self.cursorY = self.cursorY - rowHeight - 6
        return dropdown
    end

    function layout:AddSection(title, buildFn)
        local cardWidth = self:GetInnerWidth()
        local card = CreateFrame("Frame", nil, self.parent, "BackdropTemplate")
        card:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.padX, self.cursorY)
        card:SetWidth(cardWidth)
        card:SetBackdrop(CARD_BACKDROP)
        card:SetBackdropColor(0.10, 0.10, 0.13, 0.85)
        card:SetBackdropBorderColor(0.32, 0.32, 0.38, 0.90)

        local header = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        header:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -10)
        header:SetText(title)

        local divider = card:CreateTexture(nil, "ARTWORK")
        divider:SetColorTexture(0.35, 0.35, 0.42, 0.65)
        divider:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -28)
        divider:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -28)
        divider:SetHeight(1)

        local inner = _zpCreateLayoutBuilder(card, cardWidth, 12, 36)
        if buildFn then
            buildFn(inner, card)
        end

        local totalHeight = math.max(52, inner:GetUsedHeight() + 8)
        card:SetHeight(totalHeight)

        self.cursorY = self.cursorY - totalHeight - 10
        return card
    end

    return layout
end

--------------------------------------------------------------------------------
-- Public UI Sync & Window Control Helpers
--------------------------------------------------------------------------------

function ns.UpdateUnlockButtonLabel(isUnlocked)
    if _zp_unlockBannerButton then
        if isUnlocked then
            _zp_unlockBannerButton:SetText("Lock Banner")
        else
            _zp_unlockBannerButton:SetText("Unlock Banner")
        end
    end
end

function ns.RefreshStatsUI()
    if _zp_statsRefreshFn then
        _zp_statsRefreshFn()
    end
end

function ns.RefreshSettingsUI()
    _zp_isRefreshingUI = true
    for _, refreshFn in ipairs(_zp_uiRefreshFns) do
        refreshFn()
    end
    _zp_isRefreshingUI = false
    ns.RefreshStatsUI()
end

function ns.ToggleSettingsWindow(forceShow, tabKey)
    if not _zp_settingsWindow then return end

    if forceShow == true then
        _zp_settingsWindow:Show()
    elseif forceShow == false then
        _zp_settingsWindow:Hide()
        return
    else
        if _zp_settingsWindow:IsShown() then
            _zp_settingsWindow:Hide()
            return
        else
            _zp_settingsWindow:Show()
        end
    end

    if tabKey and _zp_selectTabFn then
        _zp_selectTabFn(tabKey)
    end
    ns.RefreshSettingsUI()
end

--------------------------------------------------------------------------------
-- Tab Content Builders
--------------------------------------------------------------------------------

local function _zpBuildGeneralTab(layout, callbacks)
    local contentFilterCheckboxes = {}
    local killTypeFilterCheckboxes = {}
    local eventToggleCheckboxes = {}
    local multiKillWindowSlider = nil
    local resetOnZoneChangeCheckbox = nil
    local trackPetKillsCheckbox = nil
    local bragEmoteCheckbox = nil
    local useCharCheckbox = nil
    local profileStatusText = nil
    local copyFromAccountBtn = nil
    local copyToAccountBtn = nil
    local showUpdatePopupsCheckbox = nil

    local function notifyProfileChanged()
        ns.RefreshSettingsUI()
        if callbacks.onSettingsProfileChanged then
            callbacks.onSettingsProfileChanged()
        end
    end

    local function getProfileStatusLabel()
        if ns.IsUsingCharacterSettings() then
            return "Active Profile: |cffffd700Per-Character|r (overrides account-wide settings)"
        end
        return "Active Profile: |cff33ff33Account-Wide|r (shared across characters)"
    end

    layout:AddSection("Content Filters", function(sec)
        sec:AddText(
            "Choose where ZPownage tracks kills, deaths, and plays announcements:",
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            6
        )

        local filters = ns.GetSettings().contentFilters or {}
        local gridItems = {}
        for _, def in ipairs(ns.CONTENT_FILTER_DEFINITIONS) do
            table.insert(gridItems, {
                key = def.key,
                name = "_zp_checkFilter_" .. def.key,
                label = def.label,
                checked = filters[def.key] == true,
                onClick = function(_, isChecked)
                    local currentFilters = ns.GetSettings().contentFilters
                    if type(currentFilters) == "table" then
                        currentFilters[def.key] = isChecked and true or false
                    end
                end
            })
        end

        contentFilterCheckboxes = sec:AddCheckboxGrid(gridItems, 2)

        sec:AddButtonRow({
            {
                name = "_zp_myButtonFilterPvp",
                text = "PvP Only",
                width = 95,
                onClick = function()
                    ns.ApplyContentFilterPreset("pvp")
                end
            },
            {
                name = "_zp_myButtonFilterAll",
                text = "Enable All",
                width = 95,
                onClick = function()
                    ns.ApplyContentFilterPreset("all")
                end
            },
            {
                name = "_zp_myButtonFilterNone",
                text = "Disable All",
                width = 95,
                onClick = function()
                    ns.ApplyContentFilterPreset("none")
                end
            }
        })
    end)

    layout:AddSection("Kill Type Filters", function(sec)
        sec:AddText(
            "Choose which target types are tracked and announced (PvP and PvE streaks & stats are tracked separately):",
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            6
        )

        local killFilters = ns.GetSettings().killTypeFilters or {}
        local gridItems = {}
        for _, def in ipairs(ns.KILL_TYPE_FILTER_DEFINITIONS) do
            table.insert(gridItems, {
                key = def.key,
                name = "_zp_checkKillType_" .. def.key,
                label = def.label,
                checked = killFilters[def.key] ~= false,
                onClick = function(_, isChecked)
                    local currentFilters = ns.GetSettings().killTypeFilters
                    if type(currentFilters) == "table" then
                        currentFilters[def.key] = isChecked and true or false
                    end
                    if callbacks.onKillTypeFiltersChanged then
                        callbacks.onKillTypeFiltersChanged()
                    end
                end
            })
        end

        killTypeFilterCheckboxes = sec:AddCheckboxGrid(gridItems, 2)

        sec:AddText(
            "Note: Boss Kills in Event Announcements fire on boss encounter victories independently of Non-Player Kills.",
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            4
        )
    end)

    layout:AddSection("Event Announcements", function(sec)
        sec:AddText(
            "Enable or mute specific announcement categories (stats and kill streaks are still tracked):",
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            6
        )

        local toggles = ns.GetSettings().eventToggles or {}
        local gridItems = {}
        for _, def in ipairs(ns.EVENT_TOGGLE_DEFINITIONS) do
            table.insert(gridItems, {
                key = def.key,
                name = "_zp_checkEvent_" .. def.key,
                label = def.label,
                checked = toggles[def.key] ~= false,
                onClick = function(_, isChecked)
                    local currentToggles = ns.GetSettings().eventToggles
                    if type(currentToggles) == "table" then
                        currentToggles[def.key] = isChecked and true or false
                    end
                end
            })
        end

        eventToggleCheckboxes = sec:AddCheckboxGrid(gridItems, 2)

        sec:AddButtonRow({
            {
                name = "_zp_myButtonEventAll",
                text = "Enable All",
                width = 95,
                onClick = function()
                    ns.SetAllEventToggles(true)
                end
            },
            {
                name = "_zp_myButtonEventNone",
                text = "Disable All",
                width = 95,
                onClick = function()
                    ns.SetAllEventToggles(false)
                end
            }
        })
    end)

    layout:AddSection("Kill & Streak Tracking", function(sec)
        multiKillWindowSlider = sec:AddSliderPair({
            name = "_zp_sliderMultiKillWindow",
            minVal = 2.0,
            maxVal = 8.0,
            step = 0.5,
            lowText = "2.0s",
            highText = "8.0s",
            initialValue = ns.GetSettings().multiKillWindow,
            formatLabel = function(v)
                return string.format("Multi-Kill Window: %.1fs", v)
            end,
            onValueChanged = function(value)
                local rounded = math.floor((value * 2) + 0.5) / 2
                ns.GetSettings().multiKillWindow = rounded
                return rounded
            end
        }, nil)

        sec:AddText(
            "Maximum time allowed between consecutive kills to chain Multi-Kills (shorter for fast AoE PvE, longer for slower PvP).",
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            8
        )

        resetOnZoneChangeCheckbox = sec:AddCheckbox(
            "_zp_myCheckButtonResetOnZoneChange",
            "Reset active kill streak on zone change or /reload",
            ns.GetSettings().resetStreakOnZoneChange,
            function(_, isChecked)
                ns.GetSettings().resetStreakOnZoneChange = isChecked and true or false
            end
        )

        trackPetKillsCheckbox = sec:AddCheckbox(
            "_zp_myCheckButtonTrackPetKills",
            "Credit pet killing blows (Hunter, Warlock, etc.)",
            ns.GetSettings().trackPetKills ~= false,
            function(_, isChecked)
                ns.GetSettings().trackPetKills = isChecked and true or false
            end
        )
    end)

    layout:AddSection("Quick Actions", function(sec)
        sec:AddButtonRow({
            {
                name = "_zp_myButtonReset",
                text = "Reset Kills",
                width = 110,
                onClick = function()
                    if callbacks.resetPlayer then
                        callbacks.resetPlayer()
                    end
                    ns.RefreshStatsUI()
                end
            },
            {
                name = "_zp_myButtonTest",
                text = "Test Achievement",
                width = 140,
                onClick = function()
                    if callbacks.addAchievement then
                        callbacks.addAchievement(ns.ACHIEVEMENT_TYPE.DOUBLE, 2)
                    end
                end
            }
        })
    end)

    layout:AddSection("Auto-Brag (Multi-Kills Only)", function(sec)
        bragEmoteCheckbox = sec:AddCheckbox(
            "_zp_myCheckButtonBragEmote",
            "Announce multi-kills using /emote",
            ns.GetSettings().bragEmote,
            function(_, isChecked)
                ns.GetSettings().bragEmote = isChecked and true or false
            end
        )
    end)

    layout:AddSection("Settings Profile", function(sec)
        profileStatusText = sec:AddText(
            getProfileStatusLabel(),
            "GameFontHighlight",
            1, 1, 1,
            6
        )

        useCharCheckbox = sec:AddCheckbox(
            "_zp_myCheckButtonUseCharSettings",
            "Use per-character settings for this character",
            ns.IsUsingCharacterSettings(),
            function(_, isChecked)
                ns.SetUseCharacterSettings(isChecked)
                notifyProfileChanged()
            end
        )

        local profileButtons = sec:AddButtonRow({
            {
                name = "_zp_myButtonCopyFromAccount",
                text = "Copy from Account",
                width = 140,
                onClick = function()
                    ns.CopyAccountToCharacterSettings()
                    notifyProfileChanged()
                end
            },
            {
                name = "_zp_myButtonCopyToAccount",
                text = "Copy to Account",
                width = 130,
                onClick = function()
                    ns.CopyCharacterToAccountSettings()
                end
            }
        })
        copyFromAccountBtn = profileButtons[1]
        copyToAccountBtn = profileButtons[2]

        sec:AddText(
            "By default, settings are shared account-wide (personal records are always tracked per character). Enable per-character mode to customize this character independently.",
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            4
        )
    end)

    layout:AddSection("What's New & Updates", function(sec)
        showUpdatePopupsCheckbox = sec:AddCheckbox(
            "_zp_myCheckButtonShowUpdatePopups",
            "Show What's New popup on major updates (account-wide)",
            not ns.IsUpdatePopupsDisabled(),
            function(_, isChecked)
                ns.SetUpdatePopupsDisabled(not isChecked)
            end
        )

        sec:AddButtonRow({
            {
                name = "_zp_myButtonViewWhatsNew",
                text = "View What's New",
                width = 140,
                onClick = function()
                    if ns.ShowWhatsNewPopup then
                        ns.ShowWhatsNewPopup()
                    end
                end
            }
        })
    end)

    local function refreshGeneralTab()
        local settings = ns.GetSettings()
        local filters = settings.contentFilters or {}
        local killFilters = settings.killTypeFilters or {}
        local toggles = settings.eventToggles or {}
        local isPerChar = ns.IsUsingCharacterSettings()
        for _, def in ipairs(ns.CONTENT_FILTER_DEFINITIONS) do
            local cb = contentFilterCheckboxes[def.key]
            if cb then
                cb:SetChecked(filters[def.key] == true)
            end
        end
        for _, def in ipairs(ns.KILL_TYPE_FILTER_DEFINITIONS) do
            local cb = killTypeFilterCheckboxes[def.key]
            if cb then
                cb:SetChecked(killFilters[def.key] ~= false)
            end
        end
        for _, def in ipairs(ns.EVENT_TOGGLE_DEFINITIONS) do
            local cb = eventToggleCheckboxes[def.key]
            if cb then
                cb:SetChecked(toggles[def.key] ~= false)
            end
        end
        if multiKillWindowSlider then
            multiKillWindowSlider:SetValue(settings.multiKillWindow)
            multiKillWindowSlider.Label:SetText(string.format("Multi-Kill Window: %.1fs", settings.multiKillWindow))
        end
        if resetOnZoneChangeCheckbox then
            resetOnZoneChangeCheckbox:SetChecked(settings.resetStreakOnZoneChange ~= false)
        end
        if trackPetKillsCheckbox then
            trackPetKillsCheckbox:SetChecked(settings.trackPetKills ~= false)
        end
        if bragEmoteCheckbox then
            bragEmoteCheckbox:SetChecked(settings.bragEmote and true or false)
        end
        if useCharCheckbox then
            useCharCheckbox:SetChecked(isPerChar)
        end
        if profileStatusText then
            profileStatusText:SetText(getProfileStatusLabel())
        end
        if copyFromAccountBtn then
            copyFromAccountBtn:SetEnabled(isPerChar)
        end
        if copyToAccountBtn then
            copyToAccountBtn:SetEnabled(isPerChar)
        end
        if showUpdatePopupsCheckbox then
            showUpdatePopupsCheckbox:SetChecked(not ns.IsUpdatePopupsDisabled())
        end
    end

    refreshGeneralTab()
    table.insert(_zp_uiRefreshFns, refreshGeneralTab)
end

local function _zpBuildAudioTab(layout, callbacks)
    local soundPackDropdown = nil
    local packDescriptionText = nil
    local audioChannelDropdown = nil

    local function getActivePackDescription()
        local pack = ns.GetSoundPackOrDefault(ns.GetSettings().soundPack)
        if pack and pack.description and pack.description ~= "" then
            return pack.description
        end
        return "Select which announcer voice pack to play for achievements."
    end

    layout:AddSection("Announcer Voice Pack", function(sec)
        soundPackDropdown = sec:AddDropdownRow(
            "_zp_soundPackDropdown",
            "Voice Pack:",
            ns.GetSoundPackDropdownOptions(),
            function()
                return ns.GetSettings().soundPack
            end,
            function(packId)
                ns.GetSettings().soundPack = packId
                if packDescriptionText then
                    packDescriptionText:SetText(getActivePackDescription())
                end
                if callbacks.addAchievement then
                    callbacks.addAchievement(ns.ACHIEVEMENT_TYPE.KILLSPREE, 5)
                end
            end,
            {
                labelOffset = 135,
                dropdownWidth = 185,
                buttons = {
                    {
                        name = "_zp_myButtonPreviewAudio",
                        text = "Preview Voice",
                        width = 120,
                        onClick = function()
                            if callbacks.addAchievement then
                                callbacks.addAchievement(ns.ACHIEVEMENT_TYPE.DOUBLE, 2)
                            end
                        end
                    }
                }
            }
        )

        packDescriptionText = sec:AddText(
            getActivePackDescription(),
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            4
        )
    end)

    layout:AddSection("Sound Output Channel", function(sec)
        audioChannelDropdown = sec:AddDropdownRow(
            "_zp_audioChannelDropdown",
            "Audio Channel:",
            ns.AUDIO_CHANNELS,
            function()
                return ns.GetSettings().audioChannel
            end,
            function(channel)
                ns.GetSettings().audioChannel = channel
            end
        )

        sec:AddText(
            "Choose Master or Dialog if you mute Sound Effects (SFX) during raids or battlegrounds.",
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            4
        )
    end)

    table.insert(_zp_uiRefreshFns, function()
        if soundPackDropdown and soundPackDropdown.SyncSelection then
            soundPackDropdown:SyncSelection()
        end
        if packDescriptionText then
            packDescriptionText:SetText(getActivePackDescription())
        end
        if audioChannelDropdown and audioChannelDropdown.SyncSelection then
            audioChannelDropdown:SyncSelection()
        end
    end)
end

local function _zpBuildDisplayTab(layout, callbacks)
    local fontSizeSlider = nil
    local durationSlider = nil
    local hudEnabledCheckbox = nil
    local hudLockedCheckbox = nil
    local testHudCountdownBtn = nil

    layout:AddSection("Achievement Banner", function(sec)
        fontSizeSlider, durationSlider = sec:AddSliderPair(
            {
                name = "_zp_sliderFontSize",
                minVal = 18,
                maxVal = 72,
                step = 2,
                lowText = "18",
                highText = "72",
                initialValue = ns.GetSettings().bannerFontSize,
                formatLabel = function(v)
                    return "Font Size: " .. v
                end,
                onValueChanged = function(value)
                    local rounded = math.floor((value / 2) + 0.5) * 2
                    ns.GetSettings().bannerFontSize = rounded
                    if callbacks.banner then
                        callbacks.banner.setFontSize(rounded)
                    end
                    return rounded
                end
            },
            {
                name = "_zp_sliderDuration",
                minVal = 1.0,
                maxVal = 6.0,
                step = 0.5,
                lowText = "1.0s",
                highText = "6.0s",
                initialValue = ns.GetSettings().bannerDuration,
                formatLabel = function(v)
                    return string.format("Display Duration: %.1fs", v)
                end,
                onValueChanged = function(value)
                    local rounded = math.floor((value * 2) + 0.5) / 2
                    ns.GetSettings().bannerDuration = rounded
                    return rounded
                end
            }
        )

        local buttons = sec:AddButtonRow({
            {
                name = "_zp_myButtonUnlockBanner",
                text = "Unlock Banner",
                width = 125,
                onClick = function()
                    if callbacks.banner then
                        local nextState = not callbacks.banner.isUnlocked()
                        callbacks.banner.setUnlocked(nextState)
                        ns.UpdateUnlockButtonLabel(nextState)
                    end
                end
            },
            {
                name = "_zp_myButtonResetPos",
                text = "Reset Position",
                width = 120,
                onClick = function()
                    if callbacks.banner then
                        callbacks.banner.resetPosition()
                        ns.SendMessageToConsole("Banner position reset to default")
                    end
                end
            }
        })

        _zp_unlockBannerButton = buttons[1]
        if callbacks.banner then
            ns.UpdateUnlockButtonLabel(callbacks.banner.isUnlocked())
        end

        sec:AddText(
            "Tip: Drag this settings window aside, click Unlock Banner to reposition, and use Preview Achievement below to test changes live.",
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            4
        )
    end)

    layout:AddSection("Mini Streak HUD", function(sec)
        local settings = ns.GetSettings()

        hudEnabledCheckbox = sec:AddCheckbox(
            "_zp_myCheckButtonHudEnabled",
            "Show Mini Streak HUD",
            settings.hudEnabled == true,
            function(_, isChecked)
                local enabled = isChecked and true or false
                if callbacks.hud then
                    callbacks.hud.setEnabled(enabled)
                else
                    ns.GetSettings().hudEnabled = enabled
                end
                if testHudCountdownBtn then
                    testHudCountdownBtn:SetEnabled(enabled)
                end
            end
        )

        hudLockedCheckbox = sec:AddCheckbox(
            "_zp_myCheckButtonHudLocked",
            "Lock HUD position (click-through in combat)",
            settings.hudLocked == true,
            function(_, isChecked)
                local locked = isChecked and true or false
                if callbacks.hud then
                    callbacks.hud.setLocked(locked)
                else
                    ns.GetSettings().hudLocked = locked
                end
            end
        )

        local hudButtons = sec:AddButtonRow({
            {
                name = "_zp_myButtonResetHudPos",
                text = "Reset HUD Position",
                width = 140,
                onClick = function()
                    if callbacks.hud then
                        callbacks.hud.resetPosition()
                        ns.SendMessageToConsole("Mini Streak HUD position reset to default.")
                    end
                end
            },
            {
                name = "_zp_myButtonTestHudTimer",
                text = "Test Countdown",
                width = 125,
                onClick = function()
                    if callbacks.hud then
                        local winSec = ns.GetSettings().multiKillWindow or ns.DEFAULT_TRACKING_SETTINGS.multiKillWindow
                        callbacks.hud.startMultiKillTimer(winSec)
                    end
                end
            }
        })
        testHudCountdownBtn = hudButtons[2]
        if testHudCountdownBtn then
            testHudCountdownBtn:SetEnabled(settings.hudEnabled == true)
        end

        sec:AddText(
            "Displays a compact movable pill with your current kill streak, all-time best, and a multi-kill window countdown bar. Toggle anytime with /zp hud.",
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            4
        )
    end)

    local selectablePreviews = {}
    for _, opt in ipairs(ns.PREVIEW_ACHIEVEMENT_OPTIONS or {}) do
        if type(opt) == "table" and not opt.isTitle then
            table.insert(selectablePreviews, opt)
        end
    end
    local selectedPreview = selectablePreviews[1] or {
        value = ns.ACHIEVEMENT_TYPE.DOUBLE,
        label = "Double Kill (2)",
        killCount = 2
    }
    local previewDropdown = nil

    layout:AddSection("Preview Achievement", function(sec)
        sec:AddText(
            "Test any individual achievement banner, tier color, animation, and active announcer voice:",
            "GameFontHighlightSmall",
            0.72, 0.72, 0.76,
            8
        )

        previewDropdown = sec:AddDropdownRow(
            "_zp_previewAchievementDropdown",
            "Achievement:",
            ns.PREVIEW_ACHIEVEMENT_OPTIONS,
            function()
                return selectedPreview.value
            end,
            function(_, opt)
                if type(opt) == "table" then
                    selectedPreview = opt
                end
            end,
            {
                labelOffset = 95,
                dropdownWidth = 215,
                buttons = {
                    {
                        name = "_zp_myButtonTestBanner",
                        text = "Preview",
                        width = 90,
                        onClick = function()
                            if callbacks.addAchievement and selectedPreview then
                                callbacks.addAchievement(selectedPreview.value, selectedPreview.killCount, selectedPreview.subtext)
                            end
                        end
                    },
                    {
                        name = "_zp_myButtonRandomPreview",
                        text = "Random",
                        width = 85,
                        onClick = function()
                            if #selectablePreviews == 0 then return end
                            local nextOpt = selectablePreviews[math.random(#selectablePreviews)]
                            if #selectablePreviews > 1 and selectedPreview and nextOpt.value == selectedPreview.value then
                                for _, candidate in ipairs(selectablePreviews) do
                                    if candidate.value ~= selectedPreview.value then
                                        nextOpt = candidate
                                        break
                                    end
                                end
                            end
                            selectedPreview = nextOpt
                            if previewDropdown and previewDropdown.SyncSelection then
                                previewDropdown:SyncSelection()
                            end
                            if callbacks.addAchievement then
                                callbacks.addAchievement(selectedPreview.value, selectedPreview.killCount, selectedPreview.subtext)
                            end
                        end
                    }
                }
            }
        )
    end)

    table.insert(_zp_uiRefreshFns, function()
        local settings = ns.GetSettings()
        if fontSizeSlider then
            fontSizeSlider:SetValue(settings.bannerFontSize)
            fontSizeSlider.Label:SetText("Font Size: " .. settings.bannerFontSize)
        end
        if durationSlider then
            durationSlider:SetValue(settings.bannerDuration)
            durationSlider.Label:SetText(string.format("Display Duration: %.1fs", settings.bannerDuration))
        end
        if hudEnabledCheckbox then
            hudEnabledCheckbox:SetChecked(settings.hudEnabled == true)
        end
        if hudLockedCheckbox then
            hudLockedCheckbox:SetChecked(settings.hudLocked == true)
        end
        if testHudCountdownBtn then
            testHudCountdownBtn:SetEnabled(settings.hudEnabled == true)
        end
    end)
end

local function _zpBuildStatsTab(layout, callbacks)
    local selectedCategory = (callbacks.getDisplayCategory and callbacks.getDisplayCategory())
        or (ns.GetDefaultCategoryForCurrentContent and ns.GetDefaultCategoryForCurrentContent())
        or "pve"
    local categoryButtons = {}
    local currentStreakLabel = nil
    local currentStreakValue = nil
    local resetSessionBtn = nil
    local resetAllTimeBtn = nil
    local statRows = {}

    local statDefinitions = {
        { key = "highestSpree",     label = "Highest Killing Spree" },
        { key = "highestMultiKill", label = "Highest Multi-Kill" },
        { key = "totalKills",       label = "Total Kills" },
        { key = "totalFirstBloods", label = "First Bloods" },
        { key = "totalGodlikes",    label = "Godlikes (25+ Spree)" },
        { key = "totalDeaths",      label = "Deaths" }
    }

    local function updateCategoryToggleStyles()
        for catKey, btn in pairs(categoryButtons) do
            local isActive = (catKey == selectedCategory)
            if isActive then
                if catKey == "pvp" then
                    btn:SetBackdropColor(0.14, 0.22, 0.34, 0.95)
                    btn:SetBackdropBorderColor(0.33, 0.73, 1.00, 0.95)
                else
                    btn:SetBackdropColor(0.16, 0.26, 0.16, 0.95)
                    btn:SetBackdropBorderColor(0.25, 0.85, 0.25, 0.95)
                end
                btn.Label:SetTextColor(1.00, 1.00, 1.00, 1)
            else
                btn:SetBackdropColor(0.10, 0.10, 0.13, 0.85)
                btn:SetBackdropBorderColor(0.30, 0.30, 0.36, 0.85)
                btn.Label:SetTextColor(0.72, 0.72, 0.76, 1)
            end
        end
    end

    -- Category selector bar: [ Player (PvP) ] [ Non-Player (PvE) ]
    do
        local selectorBar = CreateFrame("Frame", nil, layout.parent)
        selectorBar:SetPoint("TOPLEFT", layout.parent, "TOPLEFT", layout.padX, layout.cursorY)
        selectorBar:SetSize(layout:GetInnerWidth(), 30)

        local categories = {
            { key = "pvp", label = "Player (PvP)" },
            { key = "pve", label = "Non-Player (PvE)" }
        }
        local btnWidth = 150
        local btnGap = 8

        for idx, spec in ipairs(categories) do
            local btn = CreateFrame("Button", "_zp_statsCategoryBtn_" .. spec.key, selectorBar, "BackdropTemplate")
            btn:SetSize(btnWidth, 26)
            btn:SetPoint("TOPLEFT", selectorBar, "TOPLEFT", (idx - 1) * (btnWidth + btnGap), 0)
            btn:SetBackdrop(TAB_BACKDROP)

            btn.Label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            btn.Label:SetPoint("CENTER", 0, 0)
            btn.Label:SetText(spec.label)

            btn:SetScript("OnClick", function()
                selectedCategory = spec.key
                updateCategoryToggleStyles()
                ns.RefreshStatsUI()
            end)
            btn:SetScript("OnEnter", function(self)
                if selectedCategory ~= spec.key then
                    self:SetBackdropBorderColor(0.55, 0.55, 0.62, 0.95)
                    self.Label:SetTextColor(0.95, 0.95, 0.98, 1)
                end
            end)
            btn:SetScript("OnLeave", function(self)
                if selectedCategory ~= spec.key then
                    self:SetBackdropBorderColor(0.30, 0.30, 0.36, 0.85)
                    self.Label:SetTextColor(0.72, 0.72, 0.76, 1)
                end
            end)

            categoryButtons[spec.key] = btn
        end

        layout.cursorY = layout.cursorY - 34
        updateCategoryToggleStyles()
    end

    layout:AddSection("Current Life", function(sec)
        local row = CreateFrame("Frame", nil, sec.parent)
        row:SetPoint("TOPLEFT", sec.parent, "TOPLEFT", sec.padX, sec.cursorY)
        row:SetSize(sec:GetInnerWidth(), 22)

        currentStreakLabel = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        currentStreakLabel:SetPoint("LEFT", row, "LEFT", 0, 0)
        currentStreakLabel:SetText("Current Kill Streak:")

        currentStreakValue = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        currentStreakValue:SetPoint("LEFT", currentStreakLabel, "RIGHT", 10, 0)
        currentStreakValue:SetTextColor(0.20, 1.00, 0.20, 1)
        currentStreakValue:SetText("0")

        sec.cursorY = sec.cursorY - 26
    end)

    layout:AddSection("Personal Records & Session Stats", function(sec)
        local innerW = sec:GetInnerWidth()
        local colSessionX = 270
        local colAllTimeX = 395

        -- Column headers
        local headerRow = CreateFrame("Frame", nil, sec.parent)
        headerRow:SetPoint("TOPLEFT", sec.parent, "TOPLEFT", sec.padX, sec.cursorY)
        headerRow:SetSize(innerW, 20)

        local hMetric = headerRow:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hMetric:SetPoint("LEFT", headerRow, "LEFT", 4, 0)
        hMetric:SetText("METRIC")

        local hSession = headerRow:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hSession:SetPoint("LEFT", headerRow, "LEFT", colSessionX, 0)
        hSession:SetText("SESSION")

        local hAllTime = headerRow:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hAllTime:SetPoint("LEFT", headerRow, "LEFT", colAllTimeX, 0)
        hAllTime:SetText("ALL-TIME BEST")

        sec.cursorY = sec.cursorY - 22

        for idx, def in ipairs(statDefinitions) do
            local row = CreateFrame("Frame", nil, sec.parent)
            row:SetPoint("TOPLEFT", sec.parent, "TOPLEFT", sec.padX, sec.cursorY)
            row:SetSize(innerW, 22)

            if idx % 2 == 1 then
                local bg = row:CreateTexture(nil, "BACKGROUND")
                bg:SetAllPoints(row)
                bg:SetColorTexture(1, 1, 1, 0.04)
            end

            local metricText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            metricText:SetPoint("LEFT", row, "LEFT", 4, 0)
            metricText:SetText(def.label)

            local sessionText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            sessionText:SetPoint("LEFT", row, "LEFT", colSessionX, 0)
            sessionText:SetText("0")

            local allTimeText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            allTimeText:SetPoint("LEFT", row, "LEFT", colAllTimeX, 0)
            allTimeText:SetTextColor(1.00, 0.84, 0.00, 1)
            allTimeText:SetText("0")

            statRows[def.key] = {
                session = sessionText,
                allTime = allTimeText
            }

            sec.cursorY = sec.cursorY - 23
        end

        sec:AddSpacer(10)

        local statsButtons = sec:AddButtonRow({
            {
                name = "_zp_myButtonStatsChat",
                text = "Print to Chat",
                width = 115,
                onClick = function()
                    if callbacks.showStatsInChat then
                        callbacks.showStatsInChat(selectedCategory)
                    else
                        ns.PrintStatsToConsole(0, 0, selectedCategory)
                    end
                end
            },
            {
                name = "_zp_myButtonResetSessionStats",
                text = "Reset Session (PvE)",
                width = 145,
                onClick = function()
                    if callbacks.resetSessionStats then
                        callbacks.resetSessionStats(selectedCategory)
                    else
                        ns.ResetSessionStats(selectedCategory)
                    end
                    ns.RefreshStatsUI()
                end
            },
            {
                name = "_zp_myButtonResetAllTimeStats",
                text = "Reset All-Time (PvE)",
                width = 150,
                onClick = function()
                    if callbacks.resetAllTimeStats then
                        callbacks.resetAllTimeStats(selectedCategory)
                    else
                        ns.ResetAllTimeStats(selectedCategory)
                    end
                    ns.RefreshStatsUI()
                end
            }
        })
        resetSessionBtn = statsButtons[2]
        resetAllTimeBtn = statsButtons[3]
    end)

    _zp_statsRefreshFn = function()
        local session = ns.GetSessionStats(selectedCategory)
        local allTime = ns.GetAllTimeStats(selectedCategory)
        local streak = callbacks.getCurrentStreak and callbacks.getCurrentStreak(selectedCategory) or 0
        local shortTag = (selectedCategory == "pvp") and "PvP" or "PvE"

        updateCategoryToggleStyles()

        if currentStreakLabel then
            currentStreakLabel:SetText("Current " .. shortTag .. " Kill Streak:")
        end
        if currentStreakValue then
            currentStreakValue:SetText(tostring(streak))
            if selectedCategory == "pvp" then
                currentStreakValue:SetTextColor(0.33, 0.73, 1.00, 1)
            else
                currentStreakValue:SetTextColor(0.20, 1.00, 0.20, 1)
            end
        end
        if resetSessionBtn then
            resetSessionBtn:SetText("Reset Session (" .. shortTag .. ")")
        end
        if resetAllTimeBtn then
            resetAllTimeBtn:SetText("Reset All-Time (" .. shortTag .. ")")
        end

        for _, def in ipairs(statDefinitions) do
            local row = statRows[def.key]
            if row then
                row.session:SetText(tostring(session[def.key] or 0))
                row.allTime:SetText(tostring(allTime[def.key] or 0))
            end
        end
    end
end

local function _zpBuildInfoTab(layout)
    local commands = {
        { "/zp",                     "Open or close the ZPownage settings window." },
        { "/zp reset",               "Reset your current kill streak counter." },
        { "/zp pvp",                 "Toggle between PvP Only (BGs/Arenas) and All Content filters." },
        { "/zp test",                "Preview achievement banner and audio playback." },
        { "/zp move",                "Unlock or lock the achievement banner for dragging." },
        { "/zp hud",                 "Toggle the compact mini streak HUD pill on or off." },
        { "/zp hud lock",            "Lock or unlock the mini streak HUD position." },
        { "/zp hud reset",           "Reset the mini streak HUD back to its default position." },
        { "/zp stats [pvp|pve]",          "Print PvP and/or PvE stats to chat." },
        { "/zp stats reset [pvp|pve]",    "Clear all-time personal records." },
        { "/zp stats reset session ...",  "Clear session stats & current streak (optional: pvp or pve)." }
    }

    layout:AddSection("Slash Commands", function(sec)
        local innerW = sec:GetInnerWidth()
        for _, entry in ipairs(commands) do
            local row = CreateFrame("Frame", nil, sec.parent)
            row:SetPoint("TOPLEFT", sec.parent, "TOPLEFT", sec.padX, sec.cursorY)
            row:SetSize(innerW, 18)

            local cmdText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            cmdText:SetPoint("LEFT", row, "LEFT", 0, 0)
            cmdText:SetWidth(155)
            cmdText:SetJustifyH("LEFT")
            cmdText:SetText(entry[1])

            local descText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            descText:SetPoint("LEFT", row, "LEFT", 160, 0)
            descText:SetWidth(innerW - 160)
            descText:SetJustifyH("LEFT")
            descText:SetText(entry[2])

            sec.cursorY = sec.cursorY - 19
        end
    end)

    layout:AddSection("Notes", function(sec)
        sec:AddText(
            "World of Warcraft: Midnight (v12.+) has brought about several changes to this addon. " ..
            "Due to new combat restrictions placed on the WoW API, this addon can no longer track kills by individual players " ..
            "or send messages in chat channels during combat. For the time being, bragging is limited to emotes, and kills are tracked at the party level.",
            "GameFontHighlightSmall",
            0.85, 0.85, 0.88,
            10
        )
        sec:AddText("--Zxeltor", "GameFontNormalSmall", 0.20, 1.00, 0.20, 4)
    end)
end

--------------------------------------------------------------------------------
-- Standalone Movable Settings Window
--------------------------------------------------------------------------------

local function _zpCreateStandaloneWindow(callbacks)
    local win = CreateFrame("Frame", "ZPownageSettingsWindow", UIParent, "BackdropTemplate")
    win:SetSize(ZP_WINDOW_WIDTH, ZP_WINDOW_HEIGHT)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    win:SetFrameStrata("MEDIUM")
    win:SetToplevel(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetBackdrop(WINDOW_BACKDROP)
    win:SetBackdropColor(0.06, 0.06, 0.08, 0.95)
    win:SetBackdropBorderColor(0.42, 0.42, 0.48, 0.95)

    win:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
    end)
    win:SetScript("OnShow", function()
        ns.RefreshSettingsUI()
    end)

    -- Allow closing with ESC
    if UISpecialFrames then
        local alreadyAdded = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "ZPownageSettingsWindow" then
                alreadyAdded = true
                break
            end
        end
        if not alreadyAdded then
            table.insert(UISpecialFrames, "ZPownageSettingsWindow")
        end
    end

    -- Title header
    local headerIcon = win:CreateTexture(nil, "ARTWORK")
    headerIcon:SetSize(28, 28)
    headerIcon:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -12)
    headerIcon:SetTexture(ns.ADDON_ICON_PATH)

    local title = win:CreateFontString(nil, "OVERLAY")
    title:SetFont(ns.GetBaseFontPath(), 24, "THICKOUTLINE")
    title:SetShadowOffset(2, -2)
    title:SetShadowColor(0, 0, 0, 0.9)
    title:SetTextColor(0.20, 1.00, 0.20, 1)
    title:SetPoint("LEFT", headerIcon, "RIGHT", 8, 0)
    title:SetText(ZP_PANEL_DISPLAY_NAME)

    local subtitle = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("LEFT", title, "RIGHT", 10, -2)
    subtitle:SetTextColor(0.68, 0.68, 0.74, 1)
    subtitle:SetText("Settings  (drag window to move)")

    -- Close button
    local closeBtn = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", win, "TOPRIGHT", -4, -4)

    -- Tab bar container
    local tabBar = CreateFrame("Frame", nil, win)
    tabBar:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -48)
    tabBar:SetPoint("TOPRIGHT", win, "TOPRIGHT", -14, -48)
    tabBar:SetHeight(28)

    local tabDivider = win:CreateTexture(nil, "ARTWORK")
    tabDivider:SetColorTexture(0.28, 0.28, 0.34, 0.9)
    tabDivider:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -78)
    tabDivider:SetPoint("TOPRIGHT", win, "TOPRIGHT", -14, -78)
    tabDivider:SetHeight(1)

    -- Scrollable content viewport
    local scrollFrame = CreateFrame("ScrollFrame", "ZPownageSettingsScrollFrame", win, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -86)
    scrollFrame:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -32, 14)

    local tabSpecs = {
        { key = "general", label = "General", build = function(l) _zpBuildGeneralTab(l, callbacks) end },
        { key = "audio",   label = "Audio",   build = function(l) _zpBuildAudioTab(l, callbacks) end },
        { key = "display", label = "Display", build = function(l) _zpBuildDisplayTab(l, callbacks) end },
        { key = "stats",   label = "Stats",   build = function(l) _zpBuildStatsTab(l, callbacks) end },
        { key = "info",    label = "Info",    build = function(l) _zpBuildInfoTab(l) end }
    }

    local tabButtons = {}
    local tabPages = {}
    local activeTabKey = nil

    local function selectTab(key)
        activeTabKey = key
        for _, spec in ipairs(tabSpecs) do
            local btn = tabButtons[spec.key]
            local page = tabPages[spec.key]
            local isActive = (spec.key == key)

            if isActive then
                btn:SetBackdropColor(0.16, 0.26, 0.16, 0.95)
                btn:SetBackdropBorderColor(0.25, 0.85, 0.25, 0.95)
                btn.Label:SetTextColor(1.00, 1.00, 1.00, 1)
                page:Show()
                scrollFrame:SetScrollChild(page)
                scrollFrame:SetVerticalScroll(0)
            else
                btn:SetBackdropColor(0.10, 0.10, 0.13, 0.85)
                btn:SetBackdropBorderColor(0.30, 0.30, 0.36, 0.85)
                btn.Label:SetTextColor(0.72, 0.72, 0.76, 1)
                page:Hide()
            end
        end

        if key == "stats" then
            ns.RefreshStatsUI()
        end
    end

    _zp_selectTabFn = selectTab

    local tabWidth = 98
    local tabGap = 6
    for i, spec in ipairs(tabSpecs) do
        local btn = CreateFrame("Button", "ZPownageTab_" .. spec.key, tabBar, "BackdropTemplate")
        btn:SetSize(tabWidth, 26)
        btn:SetPoint("TOPLEFT", tabBar, "TOPLEFT", (i - 1) * (tabWidth + tabGap), 0)
        btn:SetBackdrop(TAB_BACKDROP)

        btn.Label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        btn.Label:SetPoint("CENTER", 0, 0)
        btn.Label:SetText(spec.label)

        btn:SetScript("OnClick", function()
            selectTab(spec.key)
        end)
        btn:SetScript("OnEnter", function(self)
            if activeTabKey ~= spec.key then
                self:SetBackdropBorderColor(0.55, 0.55, 0.62, 0.95)
                self.Label:SetTextColor(0.95, 0.95, 0.98, 1)
            end
        end)
        btn:SetScript("OnLeave", function(self)
            if activeTabKey ~= spec.key then
                self:SetBackdropBorderColor(0.30, 0.30, 0.36, 0.85)
                self.Label:SetTextColor(0.72, 0.72, 0.76, 1)
            end
        end)

        -- Build page content using the vertical layout builder
        local page = CreateFrame("Frame", "ZPownageTabPage_" .. spec.key, scrollFrame)
        page:SetWidth(ZP_CONTENT_WIDTH)
        local layout = _zpCreateLayoutBuilder(page, ZP_CONTENT_WIDTH, 4, 4)
        spec.build(layout)
        page:SetHeight(math.max(360, layout:GetUsedHeight() + 12))
        page:Hide()

        tabButtons[spec.key] = btn
        tabPages[spec.key] = page
    end

    selectTab("general")
    win:Hide()
    return win
end

--------------------------------------------------------------------------------
-- Blizzard Options -> AddOns Launcher Panel
--------------------------------------------------------------------------------

local function _zpCreateBlizzardLauncherPanel()
    local panel = CreateFrame("Frame", "_zp_panel", UIParent)
    panel.name = ZP_PANEL_DISPLAY_NAME

    local panelIcon = panel:CreateTexture(nil, "ARTWORK")
    panelIcon:SetSize(42, 42)
    panelIcon:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, -18)
    panelIcon:SetTexture(ns.ADDON_ICON_PATH)

    local title = panel:CreateFontString("_zp_panel_title_fontStringMessage", "OVERLAY")
    title:SetFont(ns.GetBaseFontPath(), 36, "THICKOUTLINE")
    title:SetShadowOffset(2, -2)
    title:SetShadowColor(0, 0, 0, 0.9)
    title:SetTextColor(0.20, 1.00, 0.20, 1)
    title:SetPoint("LEFT", panelIcon, "RIGHT", 12, 0)
    title:SetText(ZP_PANEL_DISPLAY_NAME)

    local desc = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    desc:SetPoint("TOPLEFT", panelIcon, "BOTTOMLEFT", 0, -14)
    desc:SetWidth(520)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(true)
    desc:SetText(
        "Announce and display Unreal Tournament & Duke Nukem style multi-kills, killing sprees, and personal records."
    )

    local openBtn = CreateFrame("Button", "_zp_myButtonOpenSettings", panel, "UIPanelButtonTemplate")
    openBtn:SetSize(210, 32)
    openBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -20)
    openBtn:SetText("Open ZPownage Settings")
    openBtn:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then
            HideUIPanel(SettingsPanel)
        end
        ns.ToggleSettingsWindow(true)
    end)

    local tip = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tip:SetPoint("TOPLEFT", openBtn, "BOTTOMLEFT", 0, -14)
    tip:SetTextColor(0.72, 0.72, 0.76, 1)
    tip:SetText("Tip: You can also type /zp in chat at any time to open the movable settings window.")

    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    ns.settingsPanelID = category.ID
    Settings.RegisterAddOnCategory(category)
end

--------------------------------------------------------------------------------
-- Entry Point
--------------------------------------------------------------------------------

function ns.CreatePlayerConfigSettingsUI(callbacks)
    if _zp_isSettingsInitialized then return end

    callbacks = callbacks or {}
    _zp_settingsWindow = _zpCreateStandaloneWindow(callbacks)
    _zpCreateBlizzardLauncherPanel()

    _zp_isSettingsInitialized = true
end
