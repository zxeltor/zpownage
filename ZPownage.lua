local _, ns = ...

---- Main config settings
-- The max number of seconds to display a kill achievement on the screen
local _zp_const_waitForAchievementToCompleteInSeconds = 3.0

---- Runtime variables
-- The player GUI used to track kills from the combat logs
local _zp_playerGUID
-- A flag used to track debug logging
local _zp_isDebugMode = false
-- The number of consecutive kills with a death. Is reset after player death.
local _zp_numberOfPlayerKillsBeforeDeath = 0
-- The number of consecutive kills to be considered for multi kill processing.
local _zp_numberOfConsecutiveMultiKills = 0
-- The max number of seconds between consecutive kills for a new kill to be considered for multi kill processing.
local _zp_maxSecondsBetweenConsecutiveKillsForMultiKill = 4
-- Used to determine if recent consecutive kills can be considered for multi kill processing.
local _zp_timeElapsedInSecondsSinceLastKill = 0
-- Active C_Timer handle for pending multi-kill debounce.
local _zp_multiKillTimer = nil
-- Baseline all-time highest spree at the start of the current life, used to detect "NEW PERSONAL BEST!" banners.
local _zp_previousAllTimeBestSpree = 0

-- Add create our event, achievement, and mini streak HUD frames
local _zp_frame_event = ns.CreateEventFrame()
local _zp_frame_achievement, _zp_banner = ns.CreateAchievementFrame()
local _zp_frame_hud, _zp_hud = ns.CreateStreakHudFrame()
local _zpProcessAchievementQueue

local function _zpRefreshHud()
    if not _zp_hud then return end
    local allTime = ns.GetAllTimeStats()
    _zp_hud.update(_zp_numberOfPlayerKillsBeforeDeath, allTime and allTime.highestSpree or 0)
end

local function _zpGetBannerDuration()
    local settings = ns.GetSettings()
    if settings and type(settings.bannerDuration) == "number" then
        return settings.bannerDuration
    end
    return _zp_const_waitForAchievementToCompleteInSeconds
end

local function _zpGetMultiKillWindow()
    local settings = ns.GetSettings()
    if settings and type(settings.multiKillWindow) == "number" then
        return settings.multiKillWindow
    end
    return _zp_maxSecondsBetweenConsecutiveKillsForMultiKill
end

local function _zpSaveActiveStreak()
    if type(ZPownage_table_playersettings) == "table" then
        ZPownage_table_playersettings.savedStreak = _zp_numberOfPlayerKillsBeforeDeath
        ZPownage_table_playersettings.savedPreviousAllTimeBestSpree = _zp_previousAllTimeBestSpree
    end
end

local function _zpRestoreActiveStreak()
    local savedStreak = type(ZPownage_table_playersettings) == "table" and tonumber(ZPownage_table_playersettings.savedStreak) or 0
    if savedStreak and savedStreak > 0 then
        _zp_numberOfPlayerKillsBeforeDeath = savedStreak
        local savedPrevBest = tonumber(ZPownage_table_playersettings.savedPreviousAllTimeBestSpree)
        if savedPrevBest and savedPrevBest >= 0 then
            _zp_previousAllTimeBestSpree = savedPrevBest
        else
            _zp_previousAllTimeBestSpree = ns.GetAllTimeStats().highestSpree
        end
    else
        _zp_numberOfPlayerKillsBeforeDeath = 0
        _zp_previousAllTimeBestSpree = ns.GetAllTimeStats().highestSpree
    end
end

local function _zpCancelMultiKillTimer()
    if _zp_multiKillTimer then
        _zp_multiKillTimer:Cancel()
        _zp_multiKillTimer = nil
    end
end

-- A function to Reset player kill stats. Called when a player enters a new world zone/instance, or when a player dies.
local function _zpResetPlayer()
    _zpCancelMultiKillTimer()
    _zp_playerGUID = UnitGUID("player")
    _zp_numberOfPlayerKillsBeforeDeath = 0
    _zp_numberOfConsecutiveMultiKills = 0
    _zp_previousAllTimeBestSpree = ns.GetAllTimeStats().highestSpree
    _zpSaveActiveStreak()
    if _zp_hud then
        _zp_hud.clearMultiKillTimer()
    end
    _zpRefreshHud()
    ns.SendMessageToConsole("Kills have been set to zero")
    if ns.RefreshStatsUI then
        ns.RefreshStatsUI()
    end
end

-- Display an achievement message on the screen using the animated achievement frame.
local function _zpSendMessageToScreen(message, achievementType, subtext)
    if message == "" then
        _zp_banner.hide()
    else
        local color = achievementType and ns.achievementColors[achievementType] or nil
        local duration = _zpGetBannerDuration()
        _zp_banner.show(message, color, duration, function()
            if ns.GetTableLength(ns.achievementQueue) > 0 then
                _zpProcessAchievementQueue()
            end
        end, subtext)
    end
end

-- Display achievements to the console and the screen using the achievement window.
local function _zpDisplayMessageToConsoleAndScreen(achievementType, killCount, subtext)
    if _zp_isDebugMode and (achievementType == ns.ACHIEVEMENT_TYPE.DEAD or achievementType == ns.ACHIEVEMENT_TYPE.FIRSTBLOOD) then
        -- Display to the console
        ns.SendMessageToConsole(ns.achievementDisplayText[achievementType])
    else
        -- Display multi kills to the console
        if achievementType == ns.ACHIEVEMENT_TYPE.DOUBLE or achievementType == ns.ACHIEVEMENT_TYPE.MULTI or
            achievementType == ns.ACHIEVEMENT_TYPE.MEGA or achievementType == ns.ACHIEVEMENT_TYPE.MONSTER or
            achievementType == ns.ACHIEVEMENT_TYPE.ULTRA or achievementType == ns.ACHIEVEMENT_TYPE.LUDICROUS or
            achievementType == ns.ACHIEVEMENT_TYPE.HOLYSHIT then
                local multiKillCount = killCount or (_zp_numberOfConsecutiveMultiKills + 1)
                if _zp_isDebugMode then
                    ns.SendMessageToConsole("Multi Kill: " .. multiKillCount .. " kills")
                end
                ns.SendMessageToChat("Multi Kill: " .. multiKillCount .. " kills")
        elseif _zp_isDebugMode then
            -- Display killing sprees to the console
            local spreeKillCount = killCount or _zp_numberOfPlayerKillsBeforeDeath
            ns.SendMessageToConsole("Killing Spree: " .. spreeKillCount .. " kills")
        end
    end

    -- Display achievement to the screen using the achievement frame
    _zpSendMessageToScreen(ns.achievementDisplayText[achievementType], achievementType, subtext)
end

-- Function called by an event to reset the achievements frame by closing it.
local function _zpResetFrames()
    for i = #ns.achievementQueue, 1, -1 do
        ns.achievementQueue[i] = nil
    end
    _zp_frame_event:Hide()
    _zpSendMessageToScreen("")
end

-- This function processes our achievement queue table
_zpProcessAchievementQueue = function()
    if _zp_banner.isDisplaying() then
        return
    end

    if ns.GetTableLength(ns.achievementQueue) == 0 then return end

    local queueItem = ns.RemoveValueFromTableByIndex(ns.achievementQueue, 1)
    if queueItem == nil or queueItem.achievementType == nil then return end

    local achievementType = queueItem.achievementType
    local killCount = queueItem.killCount
    local subtext = queueItem.subtext

    _zpDisplayMessageToConsoleAndScreen(achievementType, killCount, subtext)

    local settings = ns.GetSettings()
    local audioFile = ns.GetSoundFile(settings and settings.soundPack, achievementType)

    if audioFile then
        local audioChannel = (settings and settings.audioChannel) or "SFX"
        local willPlay = PlaySoundFile(audioFile, audioChannel)

        if willPlay == false then
            ns.SendMessageToConsole("Error: Unable to play audio file '" .. tostring(audioFile) .. "'")
        end
    end
end

-- Used to add new achievements to the achievement queue table
local function _zpAddAchievementToQueue(achievementType, killCount, subtext, bypassEventToggle)
    if achievementType == nil then return end

    if not bypassEventToggle and not ns.IsAchievementEventEnabled(achievementType) then
        if _zp_isDebugMode then
            ns.SendMessageToConsole("Skipped muted event: " .. (ns.achievementDisplayText[achievementType] or tostring(achievementType)))
        end
        return
    end

    ns.InsertValueIntoTable(ns.achievementQueue, {
        achievementType = achievementType,
        killCount = killCount,
        subtext = subtext
    })

    if not _zp_banner.isDisplaying() then
        _zpProcessAchievementQueue()
    end
end

-- Function used to award players with a killing spree achievement.
local function _zpProcessSpree()
    local killCount = _zp_numberOfPlayerKillsBeforeDeath
    local subtext = nil
    if killCount > _zp_previousAllTimeBestSpree then
        subtext = "NEW PERSONAL BEST! (" .. killCount .. " KILLS)"
    end

    if killCount >= 30 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.WICKED, killCount, subtext)
    elseif killCount == 25 then
        ns.RecordGodlikeStat()
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.GODLIKE, killCount, subtext)
    elseif killCount == 20 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.UNSTOPPABLE, killCount, subtext)
    elseif killCount == 15 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.DOMINATING, killCount, subtext)
    elseif killCount == 10 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.RAMPAGE, killCount, subtext)
    elseif killCount == 5 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.KILLSPREE, killCount, subtext)
    end
end

-- Function used to process multikills.
-- Note: This is called by a timer in another method
local function _zpProcessMultiKill(numberOfConsecutiveMultiKills)

    -- These numbers are compared to see if a new multikill achievement is waiting to be processed.
    -- As an example, we do this so to ensure a Monster kill achievement isn't preceded by announcements
    -- for Mega, Multi, and Double.  We only want the highest achievement to be announced for a single
    -- multikill achievement
    if(numberOfConsecutiveMultiKills ~= _zp_numberOfConsecutiveMultiKills) then return end

    local killCount = _zp_numberOfConsecutiveMultiKills + 1

    -- Now we can display the achievement to the player
    if _zp_numberOfConsecutiveMultiKills >= 7 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.HOLYSHIT, killCount)
    elseif _zp_numberOfConsecutiveMultiKills == 6 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.LUDICROUS, killCount)
    elseif _zp_numberOfConsecutiveMultiKills == 5 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.MONSTER, killCount)
    elseif _zp_numberOfConsecutiveMultiKills == 4 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.ULTRA, killCount)
    elseif _zp_numberOfConsecutiveMultiKills == 3 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.MEGA, killCount)
    elseif _zp_numberOfConsecutiveMultiKills == 2 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.MULTI, killCount)
    elseif _zp_numberOfConsecutiveMultiKills == 1 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.DOUBLE, killCount)
    end

    -- Just resetting our multikill counter
    _zp_numberOfConsecutiveMultiKills = 0
    if _zp_hud then
        _zp_hud.clearMultiKillTimer()
    end

end

-- A function to process consecutive kills. Awards for building up chains of kills in quick succession.
local function _zpProcessConsecutiveKill(timeElapsedInSecondsForCurrentKill)
    local multiKillWindow = _zpGetMultiKillWindow()
    -- Determine if our new kill is within our timeout of the previous kill to be considered for multi kill processing
    if timeElapsedInSecondsForCurrentKill - _zp_timeElapsedInSecondsSinceLastKill <= multiKillWindow then

        -- Increment our multi kill count and use a timer to call our multi kill processing function.
        _zp_numberOfConsecutiveMultiKills = _zp_numberOfConsecutiveMultiKills + 1
        ns.RecordMultiKillStat(_zp_numberOfConsecutiveMultiKills + 1)
        -- We set the timer so the method is called outside the multi kill timeout. This allows a new incoming player kill
        -- inside the multi kill timeout to be considered by the multi kill processing.
        -- Example: If the player gets a double kill, and a second or two later gets a triple kill (which is inside our multi kill timeout),
        -- we want to announce/display the achievement for the triple kill instead of the double kill.
        local currentMultiKills = _zp_numberOfConsecutiveMultiKills
        _zpCancelMultiKillTimer()
        _zp_multiKillTimer = C_Timer.NewTimer(multiKillWindow + 0.1, function()
            _zp_multiKillTimer = nil
            _zpProcessMultiKill(currentMultiKills)
        end)

    end
end

-- A callback function to handle player death. Reset our player stats and display our player dead achievement :).
local function _zpProcessDeath()
    if not ns.IsCurrentContentEnabled() then
        if _zp_numberOfPlayerKillsBeforeDeath > 0 or _zp_numberOfConsecutiveMultiKills > 0 then
            _zpResetPlayer()
        end
        return
    end
    ns.RecordDeathStat()
    _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.DEAD)
    _zpResetPlayer()
end

-- A function to Process a fresh play kill
local function _zpProcessKill()

    local timeElapsedInSecondsForCurrentKill = GetTimePreciseSec()
    _zp_numberOfPlayerKillsBeforeDeath = _zp_numberOfPlayerKillsBeforeDeath + 1
    _zpSaveActiveStreak()
    ns.RecordKillStat(_zp_numberOfPlayerKillsBeforeDeath)

    if _zp_numberOfPlayerKillsBeforeDeath == 1 then
        ns.RecordFirstBloodStat()
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.FIRSTBLOOD)
    end

    if _zp_numberOfPlayerKillsBeforeDeath >= 2 then _zpProcessConsecutiveKill(timeElapsedInSecondsForCurrentKill) end
    if math.fmod(_zp_numberOfPlayerKillsBeforeDeath, 5) == 0 then _zpProcessSpree() end

    _zp_timeElapsedInSecondsSinceLastKill = timeElapsedInSecondsForCurrentKill

    _zpRefreshHud()
    if _zp_hud then
        _zp_hud.startMultiKillTimer(_zpGetMultiKillWindow())
    end

    if _zp_isDebugMode then
        ns.SendMessageToConsole("CK:" .. _zp_numberOfPlayerKillsBeforeDeath .. "|MK:" .. _zp_numberOfConsecutiveMultiKills)
    end

    if ns.RefreshStatsUI then
        ns.RefreshStatsUI()
    end

end

-- A function used to process the current combat log event.
local function _zpProcessCombatLogEvent(...)

    -- Ignore kills if the player's current content type is disabled in Content Filters
    if not ns.IsCurrentContentEnabled() then
        return
    end

    local attackerGUID, targetGUID = ...

    --[[
     The above parameters are passed by the PARTY_KILL event. We can use these to determine the source and target of the kill.
     When doing solo content, the parameters seem to work even when in combat. Unfortunately, when in a party and in combat, 
     these parameters become secret, and throw an error when you try to access them. So for now, we are just going to process kills 
     from the PARTY_KILL event without trying to determine the source and target of the kill. This means we will process all kills 
     that the player is involved in, even if they are not the killer.

     issecretvalue(value) and canaccessvalue(value) are used to determine if the parameters passed by the PARTY_KILL event are accessible or not.
     When in combat and in a party, these parameters become secret and throw an error when you try to access them. So, we use these functions to 
     check if we can access the parameters before trying to access them.
    ]]

    -- Using this for testing purposes. I want to see when this param is available.
    if _zp_isDebugMode and canaccessvalue and canaccessvalue(attackerGUID) and attackerGUID == _zp_playerGUID then
            ns.SendMessageToConsole("Player GUID: " .. tostring(attackerGUID) .. " got the kill!")
    end

    _zpProcessKill()
end

-- Function used to enable/disable debug logging to the console
local function _zpToggleDebugFlag()
    if _zp_isDebugMode then
        _zp_isDebugMode = false
        ns.SendMessageToConsole("DEBUG mode is DISABLED")
    else
        _zp_isDebugMode = true
        ns.SendMessageToConsole("DEBUG mode is ENABLED")
    end
end

-- Function to register our primary events
local function _zpRegisterPrimaryEvents(registerEvents)
    if _zp_isDebugMode then
        if registerEvents then
            ns.SendMessageToConsole("Listening to primary events")
        else
            ns.SendMessageToConsole("No longer listening to primary events")
        end
    end

    if registerEvents then
        if _zp_frame_event:IsEventRegistered("PARTY_KILL") == false then
            _zp_frame_event:RegisterEvent("PARTY_KILL")
        end

        if _zp_frame_event:IsEventRegistered("PLAYER_DEAD") == false then
            _zp_frame_event:RegisterEvent("PLAYER_DEAD")
        end
    else
        if _zp_frame_event:IsEventRegistered("PARTY_KILL") then
            _zp_frame_event:UnregisterEvent("PARTY_KILL")
        end

        if _zp_frame_event:IsEventRegistered("PLAYER_DEAD") then
            _zp_frame_event:UnregisterEvent("PLAYER_DEAD")
        end
    end
end

-- Function used to process the events registered to our events frame
local function _zpSetFrameEventScript()
    _zp_frame_event:SetScript("OnEvent", function(self, event, ...)
        if(event == nil) then return end

        if event == "PLAYER_ENTERING_WORLD" then
            local isInitialLogin, isReloadingUi = ...
            if _zp_isDebugMode then
                ns.SendMessageToConsole("PLAYER_ENTERING_WORLD fired (login=" .. tostring(isInitialLogin) .. ", reload=" .. tostring(isReloadingUi) .. ")")
            end
            ns.InitializeSavedVariables()
            _zp_banner.applySettings()
            _zp_hud.applySettings()
            _zpRegisterPrimaryEvents(true)
            _zp_playerGUID = UnitGUID("player")

            local settings = ns.GetSettings()
            local shouldResetOnZoneChange = (settings.resetStreakOnZoneChange ~= false)

            if shouldResetOnZoneChange or isInitialLogin then
                _zpResetPlayer()
            elseif isReloadingUi then
                _zpCancelMultiKillTimer()
                _zpRestoreActiveStreak()
                _zp_numberOfConsecutiveMultiKills = 0
                _zp_hud.clearMultiKillTimer()
                _zpRefreshHud()
                if _zp_isDebugMode then
                    ns.SendMessageToConsole("Preserved active streak across /reload: " .. _zp_numberOfPlayerKillsBeforeDeath)
                end
                if ns.RefreshStatsUI then
                    ns.RefreshStatsUI()
                end
            else
                _zpCancelMultiKillTimer()
                _zp_numberOfConsecutiveMultiKills = 0
                _zp_hud.clearMultiKillTimer()
                _zpRefreshHud()
                if _zp_isDebugMode then
                    ns.SendMessageToConsole("Preserved active streak across zone change: " .. _zp_numberOfPlayerKillsBeforeDeath)
                end
                if ns.RefreshStatsUI then
                    ns.RefreshStatsUI()
                end
            end

            _zpResetFrames()
            ns.CreatePlayerConfigSettingsUI({
                addAchievement = function(achievementType, killCount, subtext)
                    _zpAddAchievementToQueue(achievementType, killCount, subtext, true)
                end,
                resetPlayer = _zpResetPlayer,
                banner = _zp_banner,
                hud = _zp_hud,
                getCurrentStreak = function()
                    return _zp_numberOfPlayerKillsBeforeDeath
                end,
                showStatsInChat = function()
                    ns.PrintStatsToConsole(_zp_numberOfPlayerKillsBeforeDeath)
                end,
                resetAllTimeStats = function()
                    ns.ResetAllTimeStats()
                    _zp_previousAllTimeBestSpree = 0
                    _zpSaveActiveStreak()
                    _zpRefreshHud()
                end,
                resetSessionStats = function()
                    ns.ResetSessionStats()
                end,
                onSettingsProfileChanged = function()
                    _zp_banner.applySettings()
                    _zp_hud.applySettings()
                    _zpRefreshHud()
                end
            })

            if ns.MaybeShowWhatsNewPopupOnLogin then
                ns.MaybeShowWhatsNewPopupOnLogin()
            end
        elseif event == "PLAYER_LEAVING_WORLD" then
            if _zp_isDebugMode then
                ns.SendMessageToConsole("PLAYER_LEAVING_WORLD fired")
            end
            _zpRegisterPrimaryEvents(false)
        elseif (event == "PLAYER_ENTERING_BATTLEGROUND") then
            if _zp_isDebugMode then
                ns.SendMessageToConsole("PLAYER_ENTERING_BATTLEGROUND fired")
            end
            local filters = ns.GetSettings().contentFilters
            if not filters or filters.battlegrounds ~= false then
                _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.PREP4BATTLE)
            end
        elseif (event == "PARTY_KILL") then
            if _zp_isDebugMode then
                ns.SendMessageToConsole("PARTY_KILL fired")
            end
            _zpProcessCombatLogEvent(...)
        elseif (event == "PLAYER_DEAD") then
            if _zp_isDebugMode then
                ns.SendMessageToConsole("PLAYER_DEAD fired")
            end
            _zpProcessDeath()
        end
    end)
end

-- Define console slah commands for the addon
SLASH_ZPOWNAGE1 = "/zp"
SLASH_ZPOWNAGE2 = "/zpownage"

SlashCmdList["ZPOWNAGE"] = function(msg)
    local cmd = msg and msg:match("^%s*(.-)%s*$"):lower() or ""

    -- If debug or reset is added as a param to our slash command, then reset the addon.
    if cmd == "debug" then
        _zpToggleDebugFlag()
    elseif cmd == "reset" then
        _zpResetPlayer()
    elseif cmd == "pvp" then
        ns.TogglePvpOnlyPreset()
    elseif cmd == "test" then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.DOUBLE, 2, nil, true)
    elseif cmd == "move" then
        local nextState = not _zp_banner.isUnlocked()
        _zp_banner.setUnlocked(nextState)
        ns.UpdateUnlockButtonLabel(nextState)
        if nextState then
            ns.SendMessageToConsole("Banner UNLOCKED. Drag it to reposition, then run /zp move to lock.")
        else
            ns.SendMessageToConsole("Banner LOCKED.")
        end
    elseif cmd == "hud" then
        local nextEnabled = not _zp_hud.isEnabled()
        _zp_hud.setEnabled(nextEnabled)
        _zpRefreshHud()
        if ns.RefreshSettingsUI then
            ns.RefreshSettingsUI()
        end
        if nextEnabled then
            ns.SendMessageToConsole("Mini Streak HUD ENABLED.")
        else
            ns.SendMessageToConsole("Mini Streak HUD DISABLED.")
        end
    elseif cmd == "hud lock" then
        local nextLocked = not _zp_hud.isLocked()
        _zp_hud.setLocked(nextLocked)
        if ns.RefreshSettingsUI then
            ns.RefreshSettingsUI()
        end
        if nextLocked then
            ns.SendMessageToConsole("Mini Streak HUD LOCKED (click-through).")
        else
            ns.SendMessageToConsole("Mini Streak HUD UNLOCKED (drag to move).")
        end
    elseif cmd == "hud reset" then
        _zp_hud.resetPosition()
        ns.SendMessageToConsole("Mini Streak HUD position reset to default.")
    elseif cmd == "stats" then
        ns.PrintStatsToConsole(_zp_numberOfPlayerKillsBeforeDeath)
    elseif cmd == "stats reset" then
        ns.ResetAllTimeStats()
        _zp_previousAllTimeBestSpree = 0
        _zpSaveActiveStreak()
        _zpRefreshHud()
        if ns.RefreshStatsUI then
            ns.RefreshStatsUI()
        end
    elseif cmd == "stats reset session" then
        ns.ResetSessionStats()
        if ns.RefreshStatsUI then
            ns.RefreshStatsUI()
        end
    elseif cmd == "whatsnew" then
        if ns.ShowWhatsNewPopup then
            ns.ShowWhatsNewPopup()
        end
    else
        ns.SendUsageToConsole()

        -- Toggle the standalone ZPownage settings window
        if ns.ToggleSettingsWindow then
            ns.ToggleSettingsWindow()
        elseif Settings and Settings.OpenToCategory then
            Settings.OpenToCategory(ns.settingsPanelID)
        end
    end
end

-- Call this guy to tie event handler function to our event frame
_zpSetFrameEventScript()

-- Register and our main events with our event frame.
_zp_frame_event:RegisterEvent("PLAYER_ENTERING_WORLD")
_zp_frame_event:RegisterEvent("PLAYER_LEAVING_WORLD")
_zp_frame_event:RegisterEvent("PLAYER_ENTERING_BATTLEGROUND")
