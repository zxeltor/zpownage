local _, ns = ...

---- Define in-game UI frames used by this addon (event listener frame and achievement banner).

function ns.GetBaseFontPath()
    local fontPath = GameFontNormal and GameFontNormal:GetFont()
    return fontPath or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

local function _zpSetScaleBounds(anim, fromX, fromY, toX, toY)
    if anim.SetScaleFrom then
        anim:SetScaleFrom(fromX, fromY)
        anim:SetScaleTo(toX, toY)
    else
        anim:SetFromScale(fromX, fromY)
        anim:SetToScale(toX, toY)
    end
end

function ns.CreateEventFrame()
    local _zp_frame_event = CreateFrame("Frame", "_zpEventFrame")
    _zp_frame_event:Hide()
    return _zp_frame_event
end

function ns.CreateAchievementFrame()
    -- The achievement frame. It's used to display animated achievement banners on the screen.
    local frame = CreateFrame("Frame", "_zpAchievementFrame", UIParent, "BackdropTemplate")
    frame:SetFrameStrata("HIGH")
    frame:SetSize(460, 72)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 250)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:EnableMouse(false)

    local dragBackdrop = {
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    }

    -- Main achievement banner text using native THICKOUTLINE + drop shadow
    local fontString = frame:CreateFontString("_zp_frame_message_fontStringMessage", "OVERLAY")
    local fontPath = ns.GetBaseFontPath()
    fontString:SetFont(fontPath, ns.DEFAULT_BANNER_SETTINGS.bannerFontSize, "THICKOUTLINE")
    fontString:SetShadowOffset(2, -2)
    fontString:SetShadowColor(0, 0, 0, 0.9)
    fontString:SetTextColor(0.20, 1.00, 0.20, 1)
    fontString:SetPoint("CENTER", 0, 0)
    fontString:SetText("ZPownage Achievement Message")

    -- Optional gold subtext below the main banner (e.g. "NEW PERSONAL BEST!")
    local subtextFontString = frame:CreateFontString("_zp_frame_message_subtext", "OVERLAY")
    subtextFontString:SetFont(fontPath, math.max(12, math.floor(ns.DEFAULT_BANNER_SETTINGS.bannerFontSize * 0.45)), "THICKOUTLINE")
    subtextFontString:SetShadowOffset(1, -1)
    subtextFontString:SetShadowColor(0, 0, 0, 0.9)
    subtextFontString:SetTextColor(1.00, 0.84, 0.00, 1)
    subtextFontString:SetPoint("TOP", fontString, "BOTTOM", 0, -4)
    subtextFontString:SetText("")
    subtextFontString:Hide()

    -- Subtle drag-mode hint text (visible only while banner is unlocked)
    local dragHint = frame:CreateFontString("_zp_frame_message_dragHint", "OVERLAY", "GameFontHighlightSmall")
    dragHint:SetPoint("TOP", frame, "BOTTOM", 0, -2)
    dragHint:SetText("Drag to reposition banner (Lock in Settings or /zp move)")
    dragHint:Hide()

    -- Banner animation: punchy scale-in pop -> settle -> hold -> smooth fade-out
    local animGroup = frame:CreateAnimationGroup()

    local scaleIn = animGroup:CreateAnimation("Scale")
    scaleIn:SetOrder(1)
    scaleIn:SetDuration(0.18)
    scaleIn:SetOrigin("CENTER", 0, 0)
    _zpSetScaleBounds(scaleIn, 0.35, 0.35, 1.15, 1.15)
    scaleIn:SetSmoothing("OUT")

    local fadeIn = animGroup:CreateAnimation("Alpha")
    fadeIn:SetOrder(1)
    fadeIn:SetDuration(0.18)
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    fadeIn:SetSmoothing("OUT")

    local scaleSettle = animGroup:CreateAnimation("Scale")
    scaleSettle:SetOrder(2)
    scaleSettle:SetDuration(0.12)
    scaleSettle:SetOrigin("CENTER", 0, 0)
    _zpSetScaleBounds(scaleSettle, 1.15, 1.15, 1.0, 1.0)
    scaleSettle:SetSmoothing("IN_OUT")

    local fadeOut = animGroup:CreateAnimation("Alpha")
    fadeOut:SetOrder(3)
    fadeOut:SetStartDelay(2.25)
    fadeOut:SetDuration(0.45)
    fadeOut:SetFromAlpha(1)
    fadeOut:SetToAlpha(0)
    fadeOut:SetSmoothing("IN")

    local isUnlocked = false
    local isDisplaying = false
    local onAnimFinishedCallback = nil

    local function applyFontSize(size)
        local clampedSize = math.max(18, math.min(72, tonumber(size) or ns.DEFAULT_BANNER_SETTINGS.bannerFontSize))
        local baseFont = ns.GetBaseFontPath()
        fontString:SetFont(baseFont, clampedSize, "THICKOUTLINE")
        subtextFontString:SetFont(baseFont, math.max(12, math.floor(clampedSize * 0.45)), "THICKOUTLINE")
        frame:SetHeight(math.max(64, clampedSize + 28))
        frame:SetWidth(math.max(420, clampedSize * 12))
    end

    local function applyPosition()
        local settings = ns.GetSettings and ns.GetSettings() or nil
        local pos = (settings and settings.bannerPosition)
            or ns.DEFAULT_BANNER_SETTINGS.bannerPosition
        frame:ClearAllPoints()
        frame:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or "CENTER", pos.x or 0, pos.y or 250)
    end

    local function applySettings()
        local settings = ns.GetSettings and ns.GetSettings() or nil
        local fontSize = (settings and settings.bannerFontSize)
            or ns.DEFAULT_BANNER_SETTINGS.bannerFontSize
        applyFontSize(fontSize)
        applyPosition()
    end

    local function setUnlocked(unlock)
        isUnlocked = unlock and true or false
        frame:EnableMouse(isUnlocked)
        if isUnlocked then
            isDisplaying = false
            onAnimFinishedCallback = nil
            if animGroup:IsPlaying() then
                animGroup:Stop()
            end
            frame:SetBackdrop(dragBackdrop)
            frame:SetBackdropColor(0, 0, 0, 0.55)
            frame:SetBackdropBorderColor(0.20, 1.00, 0.20, 0.9)
            dragHint:Show()
            subtextFontString:Hide()
            fontString:SetText("ZPOWNAGE BANNER")
            fontString:SetTextColor(0.20, 1.00, 0.20, 1)
            frame:SetAlpha(1)
            frame:Show()
        else
            frame:SetBackdrop(nil)
            dragHint:Hide()
            if not animGroup:IsPlaying() then
                frame:Hide()
            end
        end
    end

    local function resetPosition()
        local defaultPos = ns.DEFAULT_BANNER_SETTINGS.bannerPosition
        local settings = ns.GetSettings and ns.GetSettings() or nil
        if settings then
            settings.bannerPosition = {
                point = defaultPos.point,
                relativePoint = defaultPos.relativePoint,
                x = defaultPos.x,
                y = defaultPos.y
            }
        end
        applyPosition()
    end

    local function showBanner(message, color, duration, onFinished, subtext)
        if animGroup:IsPlaying() then
            animGroup:Stop()
        end

        isDisplaying = true
        onAnimFinishedCallback = onFinished

        fontString:SetText(message)
        if color then
            fontString:SetTextColor(color.r, color.g, color.b, 1)
        else
            fontString:SetTextColor(0.20, 1.00, 0.20, 1)
        end

        if subtext and subtext ~= "" then
            subtextFontString:SetText(subtext)
            subtextFontString:Show()
        else
            subtextFontString:SetText("")
            subtextFontString:Hide()
        end

        local totalDuration = math.max(1.0, tonumber(duration) or ns.DEFAULT_BANNER_SETTINGS.bannerDuration)
        local introAndOutro = 0.18 + 0.12 + 0.45
        local holdDuration = math.max(0.2, totalDuration - introAndOutro)
        fadeOut:SetStartDelay(holdDuration)

        frame:SetAlpha(1)
        frame:Show()
        animGroup:Play()
    end

    local function hideBanner()
        isDisplaying = false
        onAnimFinishedCallback = nil
        if animGroup:IsPlaying() then
            animGroup:Stop()
        end
        subtextFontString:Hide()
        if isUnlocked then
            frame:SetAlpha(1)
            frame:Show()
        else
            frame:Hide()
        end
    end

    animGroup:SetScript("OnFinished", function()
        isDisplaying = false
        if isUnlocked then
            frame:SetAlpha(1)
            frame:Show()
        else
            frame:Hide()
        end

        local cb = onAnimFinishedCallback
        onAnimFinishedCallback = nil
        if cb then
            cb()
        end
    end)

    frame:SetScript("OnDragStart", function(self)
        if isUnlocked then
            self:StartMoving()
        end
    end)

    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        local settings = ns.GetSettings and ns.GetSettings() or nil
        if settings then
            settings.bannerPosition = {
                point = point or "CENTER",
                relativePoint = relativePoint or "CENTER",
                x = math.floor((x or 0) + 0.5),
                y = math.floor((y or 0) + 0.5)
            }
        end
    end)

    frame:Hide()

    local bannerController = {
        frame = frame,
        show = showBanner,
        hide = hideBanner,
        isDisplaying = function() return isDisplaying end,
        applySettings = applySettings,
        setFontSize = applyFontSize,
        setUnlocked = setUnlocked,
        isUnlocked = function() return isUnlocked end,
        resetPosition = resetPosition
    }

    return frame, bannerController
end

local function _zpGetStreakColorHex(streak)
    if streak >= 30 then
        return "|cffff1a59" -- Blazing Crimson (Wicked Sick)
    elseif streak >= 25 then
        return "|cffff380d" -- Orange-Red (Godlike)
    elseif streak >= 20 then
        return "|cffff7300" -- Vivid Orange (Unstoppable)
    elseif streak >= 10 then
        return "|cffffd700" -- Gold (Rampage / Dominating)
    elseif streak >= 1 then
        return "|cff33ff33" -- Bright Green (Active Streak)
    end
    return "|cffffffff" -- White (0)
end

local function _zpGetNowSeconds()
    if GetTimePreciseSec then
        return GetTimePreciseSec()
    end
    return GetTime()
end

function ns.CreateStreakHudFrame()
    local frame = CreateFrame("Frame", "_zpStreakHudFrame", UIParent, "BackdropTemplate")
    frame:SetFrameStrata("MEDIUM")
    frame:SetSize(200, 30)
    frame:SetPoint(
        ns.DEFAULT_HUD_SETTINGS.hudPosition.point,
        UIParent,
        ns.DEFAULT_HUD_SETTINGS.hudPosition.relativePoint,
        ns.DEFAULT_HUD_SETTINGS.hudPosition.x,
        ns.DEFAULT_HUD_SETTINGS.hudPosition.y
    )
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:EnableMouse(true)

    local hudBackdrop = {
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    }
    frame:SetBackdrop(hudBackdrop)
    frame:SetBackdropColor(0.06, 0.06, 0.09, 0.85)
    frame:SetBackdropBorderColor(0.32, 0.32, 0.38, 0.90)

    local icon = frame:CreateTexture("_zpStreakHudIcon", "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", frame, "LEFT", 7, 1)
    icon:SetTexture(ns.ADDON_ICON_PATH)

    local text = frame:CreateFontString("_zpStreakHudText", "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    text:SetJustifyH("LEFT")

    -- Subtle countdown bar along the bottom inner edge for the active multi-kill window
    local barTrack = frame:CreateTexture(nil, "ARTWORK")
    barTrack:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 4, 3)
    barTrack:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 3)
    barTrack:SetHeight(3)
    barTrack:SetColorTexture(1, 1, 1, 0.08)
    barTrack:Hide()

    local countdownBar = CreateFrame("StatusBar", "_zpStreakHudCountdownBar", frame)
    countdownBar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 4, 3)
    countdownBar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 3)
    countdownBar:SetHeight(3)
    countdownBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    countdownBar:SetMinMaxValues(0, 1)
    countdownBar:SetValue(0)
    countdownBar:SetStatusBarColor(0.20, 1.00, 0.20, 0.90)
    countdownBar:Hide()

    local isEnabled = false
    local isLocked = false
    local isHovered = false
    local currentStreakValue = 0
    local bestSpreeValue = 0
    local currentCategory = nil
    local timerEndTime = 0
    local timerDuration = 0

    local function updateBorderColor()
        if timerEndTime > 0 then
            frame:SetBackdropBorderColor(1.00, 0.72, 0.15, 0.95)
        elseif isHovered and not isLocked then
            frame:SetBackdropBorderColor(0.25, 0.85, 0.25, 0.95)
        else
            frame:SetBackdropBorderColor(0.32, 0.32, 0.38, 0.90)
        end
    end

    local function updateDisplay(streak, best, category)
        if streak ~= nil then
            currentStreakValue = math.max(0, math.floor(tonumber(streak) or 0))
        end
        if best ~= nil then
            bestSpreeValue = math.max(0, math.floor(tonumber(best) or 0))
        end
        if category ~= nil then
            currentCategory = category
        end

        local prefix
        if currentCategory == "pvp" then
            prefix = "|cff55bbffPvP|r |cffaaaaaaStreak:|r "
        elseif currentCategory == "pve" then
            prefix = "|cff66dd66PvE|r |cffaaaaaaStreak:|r "
        else
            prefix = "|cffaaaaaaStreak:|r "
        end

        local streakColor = _zpGetStreakColorHex(currentStreakValue)
        text:SetText(
            prefix .. streakColor .. currentStreakValue .. "|r" ..
            "  |cff555566" .. "||" .. "|r  " ..
            "|cffaaaaaaBest:|r |cffffd700" .. bestSpreeValue .. "|r"
        )

        local stringWidth = text:GetStringWidth() or 0
        frame:SetWidth(math.max(210, math.ceil(stringWidth) + 42))
    end

    local function clearMultiKillTimer()
        timerEndTime = 0
        timerDuration = 0
        frame:SetScript("OnUpdate", nil)
        countdownBar:SetValue(0)
        countdownBar:Hide()
        barTrack:Hide()
        updateBorderColor()
    end

    local function onCountdownUpdate()
        local remaining = timerEndTime - _zpGetNowSeconds()
        if remaining <= 0 or timerDuration <= 0 then
            clearMultiKillTimer()
            return
        end

        local progress = remaining / timerDuration
        countdownBar:SetValue(progress)

        if progress > 0.5 then
            countdownBar:SetStatusBarColor(0.20, 1.00, 0.20, 0.92)
        elseif progress > 0.25 then
            countdownBar:SetStatusBarColor(1.00, 0.80, 0.05, 0.92)
        else
            countdownBar:SetStatusBarColor(1.00, 0.25, 0.10, 0.95)
        end
    end

    local function startMultiKillTimer(durationSeconds)
        local duration = tonumber(durationSeconds) or ns.DEFAULT_TRACKING_SETTINGS.multiKillWindow
        if duration <= 0 then
            clearMultiKillTimer()
            return
        end

        timerDuration = duration
        timerEndTime = _zpGetNowSeconds() + duration
        countdownBar:SetMinMaxValues(0, 1)
        countdownBar:SetValue(1)
        countdownBar:SetStatusBarColor(0.20, 1.00, 0.20, 0.92)
        barTrack:Show()
        countdownBar:Show()
        updateBorderColor()
        frame:SetScript("OnUpdate", onCountdownUpdate)
    end

    local function applyPosition()
        local settings = ns.GetSettings and ns.GetSettings() or nil
        local pos = (settings and settings.hudPosition)
            or ns.DEFAULT_HUD_SETTINGS.hudPosition
        frame:ClearAllPoints()
        frame:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or "CENTER", pos.x or 0, pos.y or 180)
    end

    local function applySettings()
        local settings = ns.GetSettings and ns.GetSettings() or nil
        isEnabled = (settings and settings.hudEnabled == true) or false
        isLocked = (settings and settings.hudLocked == true) or false

        applyPosition()
        frame:EnableMouse(not isLocked)
        if isLocked then
            isHovered = false
        end
        updateBorderColor()

        if isEnabled then
            frame:Show()
        else
            frame:Hide()
        end
    end

    local function setEnabled(enabled)
        local settings = ns.GetSettings and ns.GetSettings() or nil
        if settings then
            settings.hudEnabled = enabled and true or false
        end
        applySettings()
    end

    local function setLocked(locked)
        local settings = ns.GetSettings and ns.GetSettings() or nil
        if settings then
            settings.hudLocked = locked and true or false
        end
        applySettings()
    end

    local function resetPosition()
        local defaultPos = ns.DEFAULT_HUD_SETTINGS.hudPosition
        local settings = ns.GetSettings and ns.GetSettings() or nil
        if settings then
            settings.hudPosition = {
                point = defaultPos.point,
                relativePoint = defaultPos.relativePoint,
                x = defaultPos.x,
                y = defaultPos.y
            }
        end
        applyPosition()
    end

    frame:SetScript("OnDragStart", function(self)
        if not isLocked then
            self:StartMoving()
        end
    end)

    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        local settings = ns.GetSettings and ns.GetSettings() or nil
        if settings then
            settings.hudPosition = {
                point = point or "CENTER",
                relativePoint = relativePoint or "CENTER",
                x = math.floor((x or 0) + 0.5),
                y = math.floor((y or 0) + 0.5)
            }
        end
    end)

    frame:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            if ns.ToggleSettingsWindow then
                ns.ToggleSettingsWindow()
            elseif Settings and Settings.OpenToCategory then
                Settings.OpenToCategory(ns.settingsPanelID)
            end
        end
    end)

    frame:SetScript("OnEnter", function(self)
        if isLocked then return end
        isHovered = true
        updateBorderColor()
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("ZPownage Streak HUD", 0.20, 1.00, 0.20)
            GameTooltip:AddLine("Left-drag to move. Right-click to open settings. Lock in Display settings or /zp hud lock.", 0.85, 0.85, 0.88, true)
            GameTooltip:Show()
        end
    end)

    frame:SetScript("OnLeave", function()
        isHovered = false
        updateBorderColor()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)

    updateDisplay(0, 0)
    frame:Hide()

    local hudController = {
        frame = frame,
        update = updateDisplay,
        startMultiKillTimer = startMultiKillTimer,
        clearMultiKillTimer = clearMultiKillTimer,
        applySettings = applySettings,
        setEnabled = setEnabled,
        setLocked = setLocked,
        isEnabled = function() return isEnabled end,
        isLocked = function() return isLocked end,
        resetPosition = resetPosition
    }

    return frame, hudController
end
