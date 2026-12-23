local _, ns = ...

---- Main config settings
-- The max number of seconds to display a kill achievement on the screen
local _zp_const_waitForAchievementToCompleteInSeconds = 3.0

---- Runtime variables
-- The player GUI used to track kills from the combat logs
local _zp_playerGUID
-- A flag used to track debug logging
local _zp_isDebugMode = false
-- The max number of seconds between consecutive kills for a new kill to be considered for multi kill processing.
local _zp_maxSecondsBetweenConsecutiveKillsForMultiKill = 4
-- Independent runtime streak and multi-kill state for Player (PvP) and Non-Player (PvE) kills.
local _zp_trackers = {
    pvp = { streak = 0, consecutiveMultiKills = 0, lastKillTime = 0, multiKillTimer = nil, prevBestSpree = 0 },
    pve = { streak = 0, consecutiveMultiKills = 0, lastKillTime = 0, multiKillTimer = nil, prevBestSpree = 0 }
}
local _zp_lastActiveCategory = nil

-- Pet kill-credit tracking state (fallback when PARTY_KILL does not fire for pet killing blows)
local _zp_petIsAttacking = false
local _zp_lastPetTargetGUID = nil
local _zp_lastPetTargetTime = 0
local _zp_recentPartyKills = {}
local _zp_lastSecretPartyKillTime = 0
local _zp_const_recentPartyKillTTL = 2.0
local _zp_const_petTargetTTL = 2.0
local _zp_const_secretPartyKillDedupWindow = 0.15

-- Add create our event, achievement, and mini streak HUD frames
local _zp_frame_event = ns.CreateEventFrame()
local _zp_frame_achievement, _zp_banner = ns.CreateAchievementFrame()
local _zp_frame_hud, _zp_hud = ns.CreateStreakHudFrame()
local _zpProcessAchievementQueue

local function _zpGetDisplayCategory()
    local content = ns.GetCurrentContentCategory()
    if content == "battlegrounds" or content == "arenas" then
        return "pvp"
    elseif content == "dungeons" or content == "raids" then
        return "pve"
    end
    if (_zp_lastActiveCategory == "pvp" or _zp_lastActiveCategory == "pve")
        and ns.IsKillTypeEnabled(_zp_lastActiveCategory) then
        return _zp_lastActiveCategory
    end
    if ns.IsKillTypeEnabled("pvp") and not ns.IsKillTypeEnabled("pve") then
        return "pvp"
    end
    return "pve"
end

local function _zpRefreshHud()
    if not _zp_hud then return end
    local category = _zpGetDisplayCategory()
    local tracker = _zp_trackers[category]
    local allTime = ns.GetAllTimeStats(category)
    _zp_hud.update(tracker.streak, allTime and allTime.highestSpree or 0, category)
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
        ZPownage_table_playersettings.savedStreak = _zp_trackers.pve.streak
        ZPownage_table_playersettings.savedPreviousAllTimeBestSpree = _zp_trackers.pve.prevBestSpree
        ZPownage_table_playersettings.savedPvpStreak = _zp_trackers.pvp.streak
        ZPownage_table_playersettings.savedPreviousAllTimeBestPvpSpree = _zp_trackers.pvp.prevBestSpree
    end
end

local function _zpRestoreActiveStreak()
    local isTable = (type(ZPownage_table_playersettings) == "table")

    local savedPveStreak = isTable and tonumber(ZPownage_table_playersettings.savedStreak) or 0
    if savedPveStreak and savedPveStreak > 0 then
        _zp_trackers.pve.streak = savedPveStreak
        local savedPrevBest = tonumber(ZPownage_table_playersettings.savedPreviousAllTimeBestSpree)
        if savedPrevBest and savedPrevBest >= 0 then
            _zp_trackers.pve.prevBestSpree = savedPrevBest
        else
            _zp_trackers.pve.prevBestSpree = ns.GetAllTimeStats("pve").highestSpree
        end
    else
        _zp_trackers.pve.streak = 0
        _zp_trackers.pve.prevBestSpree = ns.GetAllTimeStats("pve").highestSpree
    end

    local savedPvpStreak = isTable and tonumber(ZPownage_table_playersettings.savedPvpStreak) or 0
    if savedPvpStreak and savedPvpStreak > 0 then
        _zp_trackers.pvp.streak = savedPvpStreak
        local savedPrevPvpBest = tonumber(ZPownage_table_playersettings.savedPreviousAllTimeBestPvpSpree)
        if savedPrevPvpBest and savedPrevPvpBest >= 0 then
            _zp_trackers.pvp.prevBestSpree = savedPrevPvpBest
        else
            _zp_trackers.pvp.prevBestSpree = ns.GetAllTimeStats("pvp").highestSpree
        end
    else
        _zp_trackers.pvp.streak = 0
        _zp_trackers.pvp.prevBestSpree = ns.GetAllTimeStats("pvp").highestSpree
    end
end

local function _zpCancelMultiKillTimer(category)
    if category == "pvp" or category == "pve" then
        local tracker = _zp_trackers[category]
        if tracker.multiKillTimer then
            tracker.multiKillTimer:Cancel()
            tracker.multiKillTimer = nil
        end
        return
    end

    for _, tracker in pairs(_zp_trackers) do
        if tracker.multiKillTimer then
            tracker.multiKillTimer:Cancel()
            tracker.multiKillTimer = nil
        end
    end
end

-- A function to Reset player kill stats. Called when a player enters a new world zone/instance, or when a player dies.
local function _zpResetPlayer(category, silent)
    _zp_playerGUID = UnitGUID("player")

    local categoriesToReset = (category == "pvp" or category == "pve") and { category } or { "pvp", "pve" }
    for _, cat in ipairs(categoriesToReset) do
        _zpCancelMultiKillTimer(cat)
        local tracker = _zp_trackers[cat]
        tracker.streak = 0
        tracker.consecutiveMultiKills = 0
        tracker.lastKillTime = 0
        tracker.prevBestSpree = ns.GetAllTimeStats(cat).highestSpree
    end

    if category == nil then
        _zp_lastActiveCategory = nil
    end

    _zpSaveActiveStreak()
    if _zp_hud and (category == nil or category == _zpGetDisplayCategory()) then
        _zp_hud.clearMultiKillTimer()
    end
    _zpRefreshHud()
    if not silent then
        ns.SendMessageToConsole("Kills have been set to zero")
    end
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
    if _zp_isDebugMode and (achievementType == ns.ACHIEVEMENT_TYPE.DEAD or achievementType == ns.ACHIEVEMENT_TYPE.FIRSTBLOOD or achievementType == ns.ACHIEVEMENT_TYPE.BOSSKILL or achievementType == ns.ACHIEVEMENT_TYPE.PREP4BATTLE) then
        -- Display to the console
        local label = ns.achievementDisplayText[achievementType] or tostring(achievementType)
        if subtext and subtext ~= "" then
            ns.SendMessageToConsole(label .. " (" .. subtext .. ")")
        else
            ns.SendMessageToConsole(label)
        end
    else
        -- Display multi kills to the console
        if achievementType == ns.ACHIEVEMENT_TYPE.DOUBLE or achievementType == ns.ACHIEVEMENT_TYPE.MULTI or
            achievementType == ns.ACHIEVEMENT_TYPE.MEGA or achievementType == ns.ACHIEVEMENT_TYPE.MONSTER or
            achievementType == ns.ACHIEVEMENT_TYPE.ULTRA or achievementType == ns.ACHIEVEMENT_TYPE.LUDICROUS or
            achievementType == ns.ACHIEVEMENT_TYPE.HOLYSHIT then
                local activeTracker = _zp_trackers[_zpGetDisplayCategory()]
                local multiKillCount = killCount or (activeTracker.consecutiveMultiKills + 1)
                if _zp_isDebugMode then
                    ns.SendMessageToConsole("Multi Kill: " .. multiKillCount .. " kills")
                end
                ns.SendMessageToChat("Multi Kill: " .. multiKillCount .. " kills")
        elseif _zp_isDebugMode then
            -- Display killing sprees to the console
            local activeTracker = _zp_trackers[_zpGetDisplayCategory()]
            local spreeKillCount = killCount or activeTracker.streak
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
local function _zpProcessSpree(category)
    local tracker = _zp_trackers[category]
    local killCount = tracker.streak
    local subtext = nil
    if killCount > tracker.prevBestSpree then
        local categoryLabel = (category == "pvp") and "PVP" or "PVE"
        subtext = "NEW " .. categoryLabel .. " BEST! (" .. killCount .. " KILLS)"
    end

    if killCount >= 30 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.WICKED, killCount, subtext)
    elseif killCount == 25 then
        ns.RecordGodlikeStat(category)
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
local function _zpProcessMultiKill(category, expectedCount)
    local tracker = _zp_trackers[category]

    -- These numbers are compared to see if a new multikill achievement is waiting to be processed.
    -- As an example, we do this so to ensure a Monster kill achievement isn't preceded by announcements
    -- for Mega, Multi, and Double.  We only want the highest achievement to be announced for a single
    -- multikill achievement
    if expectedCount ~= tracker.consecutiveMultiKills then return end

    local killCount = tracker.consecutiveMultiKills + 1

    -- Now we can display the achievement to the player
    if tracker.consecutiveMultiKills >= 7 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.HOLYSHIT, killCount)
    elseif tracker.consecutiveMultiKills == 6 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.LUDICROUS, killCount)
    elseif tracker.consecutiveMultiKills == 5 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.MONSTER, killCount)
    elseif tracker.consecutiveMultiKills == 4 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.ULTRA, killCount)
    elseif tracker.consecutiveMultiKills == 3 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.MEGA, killCount)
    elseif tracker.consecutiveMultiKills == 2 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.MULTI, killCount)
    elseif tracker.consecutiveMultiKills == 1 then
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.DOUBLE, killCount)
    end

    -- Just resetting our multikill counter
    tracker.consecutiveMultiKills = 0
    if _zp_hud and _zpGetDisplayCategory() == category then
        _zp_hud.clearMultiKillTimer()
    end

end

-- A function to process consecutive kills. Awards for building up chains of kills in quick succession.
local function _zpProcessConsecutiveKill(category, timeElapsedInSecondsForCurrentKill)
    local tracker = _zp_trackers[category]
    local multiKillWindow = _zpGetMultiKillWindow()
    -- Determine if our new kill is within our timeout of the previous kill to be considered for multi kill processing
    if timeElapsedInSecondsForCurrentKill - tracker.lastKillTime <= multiKillWindow then

        -- Increment our multi kill count and use a timer to call our multi kill processing function.
        tracker.consecutiveMultiKills = tracker.consecutiveMultiKills + 1
        ns.RecordMultiKillStat(tracker.consecutiveMultiKills + 1, category)
        -- We set the timer so the method is called outside the multi kill timeout. This allows a new incoming player kill
        -- inside the multi kill timeout to be considered by the multi kill processing.
        -- Example: If the player gets a double kill, and a second or two later gets a triple kill (which is inside our multi kill timeout),
        -- we want to announce/display the achievement for the triple kill instead of the double kill.
        local currentMultiKills = tracker.consecutiveMultiKills
        _zpCancelMultiKillTimer(category)
        tracker.multiKillTimer = C_Timer.NewTimer(multiKillWindow + 0.1, function()
            tracker.multiKillTimer = nil
            _zpProcessMultiKill(category, currentMultiKills)
        end)

    end
end

-- Determine which category a player death belongs to based on current zone and active streaks.
local function _zpGetDeathCategory()
    local content = ns.GetCurrentContentCategory()
    if content == "battlegrounds" or content == "arenas" then
        return "pvp"
    elseif content == "dungeons" or content == "raids" then
        return "pve"
    end

    -- Open World: attribute death to active streak category, falling back to last active or enabled filter
    local pvpStreak = _zp_trackers.pvp.streak
    local pveStreak = _zp_trackers.pve.streak
    if pvpStreak > 0 and pveStreak == 0 then
        return "pvp"
    elseif pveStreak > 0 and pvpStreak == 0 then
        return "pve"
    elseif pvpStreak > 0 and pveStreak > 0 then
        return _zp_lastActiveCategory or "pve"
    end

    if ns.IsKillTypeEnabled("pvp") and not ns.IsKillTypeEnabled("pve") then
        return "pvp"
    end
    return "pve"
end

-- A callback function to handle player death. Reset our player stats and display our player dead achievement :).
local function _zpProcessDeath()
    if not ns.IsCurrentContentEnabled() then
        if _zp_trackers.pvp.streak > 0 or _zp_trackers.pvp.consecutiveMultiKills > 0
            or _zp_trackers.pve.streak > 0 or _zp_trackers.pve.consecutiveMultiKills > 0 then
            _zpResetPlayer()
        end
        return
    end
    local deathCategory = _zpGetDeathCategory()
    ns.RecordDeathStat(deathCategory)
    _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.DEAD)
    _zpResetPlayer()
end

-- Safely check whether a GUID value is non-secret and a non-empty string.
local function _zpIsAccessibleGUID(guid)
    if canaccessvalue and not canaccessvalue(guid) then
        return false
    end
    return type(guid) == "string" and guid ~= ""
end

-- Safely read the pet's current target GUID without touching secret values.
local function _zpGetPetTargetGUID()
    if not UnitExists("pet") then
        return nil
    end
    local targetGUID = UnitGUID("pettarget")
    if _zpIsAccessibleGUID(targetGUID) then
        return targetGUID
    end
    return nil
end

-- Prune expired entries from the short-lived recent-kills deduplication table.
local function _zpPruneRecentKills(now)
    for guid, timestamp in pairs(_zp_recentPartyKills) do
        if (now - timestamp) > _zp_const_recentPartyKillTTL then
            _zp_recentPartyKills[guid] = nil
        end
    end
end

-- Reset transient pet attack/target tracking state.
local function _zpResetPetTrackingState()
    _zp_petIsAttacking = false
    _zp_lastPetTargetGUID = nil
    _zp_lastPetTargetTime = 0
end

-- Classify a kill as "pvp" (player target) or "pve" (non-player target), falling back to instance type when GUID is secret.
local function _zpClassifyKill(targetGUID)
    if _zpIsAccessibleGUID(targetGUID) then
        if string.find(targetGUID, "^Player%-") then
            return "pvp"
        end
        return "pve"
    end
    return ns.GetDefaultCategoryForCurrentContent()
end

-- A function to Process a fresh kill in the given category ("pvp" or "pve")
local function _zpProcessKill(category)
    local tracker = _zp_trackers[category]
    local timeElapsedInSecondsForCurrentKill = GetTimePreciseSec()

    _zp_lastActiveCategory = category
    tracker.streak = tracker.streak + 1
    _zpSaveActiveStreak()
    ns.RecordKillStat(tracker.streak, category)

    if tracker.streak == 1 then
        ns.RecordFirstBloodStat(category)
        _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.FIRSTBLOOD)
    end

    if tracker.streak >= 2 then _zpProcessConsecutiveKill(category, timeElapsedInSecondsForCurrentKill) end
    if math.fmod(tracker.streak, 5) == 0 then _zpProcessSpree(category) end

    tracker.lastKillTime = timeElapsedInSecondsForCurrentKill

    _zpRefreshHud()
    if _zp_hud and _zpGetDisplayCategory() == category then
        _zp_hud.startMultiKillTimer(_zpGetMultiKillWindow())
    end

    if _zp_isDebugMode then
        ns.SendMessageToConsole("[" .. string.upper(category) .. "] CK:" .. tracker.streak .. "|MK:" .. tracker.consecutiveMultiKills)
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
     these parameters become secret, and throw an error when you try to access them. When targetGUID is accessible, we classify
     the kill directly (Player-* => pvp, otherwise pve); when secret, we fall back to the current instance type.
    ]]

    local now = GetTimePreciseSec()
    _zpPruneRecentKills(now)

    local hasAccessibleTargetGUID = _zpIsAccessibleGUID(targetGUID)
    if hasAccessibleTargetGUID then
        if _zp_recentPartyKills[targetGUID] then
            if _zp_isDebugMode then
                ns.SendMessageToConsole("PARTY_KILL skipped (already credited): " .. targetGUID)
            end
            return
        end
        _zp_recentPartyKills[targetGUID] = now
    else
        _zp_lastSecretPartyKillTime = now
    end

    -- Using this for testing purposes. I want to see when this param is available.
    if _zp_isDebugMode and _zpIsAccessibleGUID(attackerGUID) and attackerGUID == _zp_playerGUID then
        ns.SendMessageToConsole("Player GUID: " .. tostring(attackerGUID) .. " got the kill!")
    end

    local category = _zpClassifyKill(targetGUID)
    if not ns.IsKillTypeEnabled(category) then
        if _zp_isDebugMode then
            ns.SendMessageToConsole("Ignored " .. string.upper(category) .. " kill (disabled in Kill Type Filters)")
        end
        return
    end

    if _zp_isDebugMode then
        ns.SendMessageToConsole("Kill credited via PARTY_KILL [" .. string.upper(category) .. "] target=" .. (hasAccessibleTargetGUID and targetGUID or "<secret>"))
    end

    _zpProcessKill(category)
end

-- Fallback kill handler for pet killing blows when PARTY_KILL does not fire.
local function _zpProcessUnitDied(deadGUID)
    if not ns.IsPetKillTrackingEnabled() then
        return
    end
    if not UnitExists("pet") then
        return
    end
    if not ns.IsCurrentContentEnabled() then
        return
    end
    if not _zpIsAccessibleGUID(deadGUID) then
        return
    end

    local now = GetTimePreciseSec()
    local currentPetTargetGUID = _zpGetPetTargetGUID()
    local petInCombat = _zp_petIsAttacking or UnitAffectingCombat("pet")
    local matchesCurrentTarget = (currentPetTargetGUID ~= nil and currentPetTargetGUID == deadGUID)
    local matchesCachedTarget = (_zp_lastPetTargetGUID ~= nil and _zp_lastPetTargetGUID == deadGUID)
        and (petInCombat or (_zp_lastPetTargetTime > 0 and (now - _zp_lastPetTargetTime) <= _zp_const_petTargetTTL))
    if not matchesCurrentTarget and not matchesCachedTarget then
        return
    end

    _zpPruneRecentKills(now)

    if _zp_recentPartyKills[deadGUID] then
        if _zp_isDebugMode then
            ns.SendMessageToConsole("UNIT_DIED skipped (already credited by PARTY_KILL): " .. deadGUID)
        end
        return
    end

    if _zp_lastSecretPartyKillTime > 0 and (now - _zp_lastSecretPartyKillTime) <= _zp_const_secretPartyKillDedupWindow then
        if _zp_isDebugMode then
            ns.SendMessageToConsole("UNIT_DIED skipped (within secret PARTY_KILL dedup window): " .. deadGUID)
        end
        return
    end

    local category = _zpClassifyKill(deadGUID)
    if not ns.IsKillTypeEnabled(category) then
        if _zp_isDebugMode then
            ns.SendMessageToConsole("Ignored pet " .. string.upper(category) .. " kill via UNIT_DIED (disabled in Kill Type Filters)")
        end
        return
    end

    _zp_recentPartyKills[deadGUID] = now
    if _zp_lastPetTargetGUID == deadGUID then
        _zp_lastPetTargetGUID = nil
        _zp_lastPetTargetTime = 0
    end

    if _zp_isDebugMode then
        ns.SendMessageToConsole("Pet kill credited via UNIT_DIED [" .. string.upper(category) .. "] target=" .. deadGUID)
    end

    _zpProcessKill(category)
end

-- Handle boss encounter victories (fires independently of killTypeFilters.nonPlayers and does not increment kill counts).
local function _zpProcessEncounterEnd(encounterID, encounterName, difficultyID, groupSize, success)
    if success ~= 1 then
        return
    end
    if not ns.IsCurrentContentEnabled() then
        return
    end

    local subtext = (type(encounterName) == "string" and encounterName ~= "") and encounterName or nil
    _zpAddAchievementToQueue(ns.ACHIEVEMENT_TYPE.BOSSKILL, nil, subtext)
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

        if _zp_frame_event:IsEventRegistered("UNIT_DIED") == false then
            local ok, err = pcall(_zp_frame_event.RegisterEvent, _zp_frame_event, "UNIT_DIED")
            if not ok and _zp_isDebugMode then
                ns.SendMessageToConsole("Unable to register UNIT_DIED: " .. tostring(err))
            end
        end

        if _zp_frame_event:IsEventRegistered("PET_ATTACK_START") == false then
            _zp_frame_event:RegisterEvent("PET_ATTACK_START")
        end

        if _zp_frame_event:IsEventRegistered("PET_ATTACK_STOP") == false then
            _zp_frame_event:RegisterEvent("PET_ATTACK_STOP")
        end

        if _zp_frame_event:IsEventRegistered("UNIT_TARGET") == false then
            if _zp_frame_event.RegisterUnitEvent then
                _zp_frame_event:RegisterUnitEvent("UNIT_TARGET", "pet")
            else
                _zp_frame_event:RegisterEvent("UNIT_TARGET")
            end
        end

        if _zp_frame_event:IsEventRegistered("PLAYER_DEAD") == false then
            _zp_frame_event:RegisterEvent("PLAYER_DEAD")
        end

        if _zp_frame_event:IsEventRegistered("ENCOUNTER_END") == false then
            _zp_frame_event:RegisterEvent("ENCOUNTER_END")
        end
    else
        if _zp_frame_event:IsEventRegistered("PARTY_KILL") then
            _zp_frame_event:UnregisterEvent("PARTY_KILL")
        end

        if _zp_frame_event:IsEventRegistered("UNIT_DIED") then
            pcall(_zp_frame_event.UnregisterEvent, _zp_frame_event, "UNIT_DIED")
        end

        if _zp_frame_event:IsEventRegistered("PET_ATTACK_START") then
            _zp_frame_event:UnregisterEvent("PET_ATTACK_START")
        end

        if _zp_frame_event:IsEventRegistered("PET_ATTACK_STOP") then
            _zp_frame_event:UnregisterEvent("PET_ATTACK_STOP")
        end

        if _zp_frame_event:IsEventRegistered("UNIT_TARGET") then
            _zp_frame_event:UnregisterEvent("UNIT_TARGET")
        end

        if _zp_frame_event:IsEventRegistered("PLAYER_DEAD") then
            _zp_frame_event:UnregisterEvent("PLAYER_DEAD")
        end

        if _zp_frame_event:IsEventRegistered("ENCOUNTER_END") then
            _zp_frame_event:UnregisterEvent("ENCOUNTER_END")
        end

        _zpResetPetTrackingState()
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
            _zp_lastPetTargetGUID = _zpGetPetTargetGUID()
            _zp_lastPetTargetTime = _zp_lastPetTargetGUID and GetTimePreciseSec() or 0

            local settings = ns.GetSettings()
            local shouldResetOnZoneChange = (settings.resetStreakOnZoneChange ~= false)

            if shouldResetOnZoneChange or isInitialLogin then
                _zpResetPlayer()
            elseif isReloadingUi then
                _zpCancelMultiKillTimer()
                _zpRestoreActiveStreak()
                _zp_trackers.pvp.consecutiveMultiKills = 0
                _zp_trackers.pve.consecutiveMultiKills = 0
                _zp_hud.clearMultiKillTimer()
                _zpRefreshHud()
                if _zp_isDebugMode then
                    ns.SendMessageToConsole("Preserved active streaks across /reload (PvP: " .. _zp_trackers.pvp.streak .. ", PvE: " .. _zp_trackers.pve.streak .. ")")
                end
                if ns.RefreshStatsUI then
                    ns.RefreshStatsUI()
                end
            else
                _zpCancelMultiKillTimer()
                _zp_trackers.pvp.consecutiveMultiKills = 0
                _zp_trackers.pve.consecutiveMultiKills = 0
                _zp_trackers.pvp.lastKillTime = 0
                _zp_trackers.pve.lastKillTime = 0
                _zp_hud.clearMultiKillTimer()
                _zpRefreshHud()
                if _zp_isDebugMode then
                    ns.SendMessageToConsole("Preserved active streaks across zone change (PvP: " .. _zp_trackers.pvp.streak .. ", PvE: " .. _zp_trackers.pve.streak .. ")")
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
                getCurrentStreak = function(category)
                    local cat = (category == "pvp" or category == "pve") and category or _zpGetDisplayCategory()
                    return _zp_trackers[cat].streak
                end,
                getDisplayCategory = _zpGetDisplayCategory,
                showStatsInChat = function(filterCategory)
                    ns.PrintStatsToConsole(_zp_trackers.pvp.streak, _zp_trackers.pve.streak, filterCategory)
                end,
                resetAllTimeStats = function(category)
                    ns.ResetAllTimeStats(category)
                    if category == "pvp" or category == "pve" then
                        _zp_trackers[category].prevBestSpree = 0
                    else
                        _zp_trackers.pvp.prevBestSpree = 0
                        _zp_trackers.pve.prevBestSpree = 0
                    end
                    _zpSaveActiveStreak()
                    _zpRefreshHud()
                end,
                resetSessionStats = function(category)
                    ns.ResetSessionStats(category)
                    _zpResetPlayer(category, true)
                end,
                onKillTypeFiltersChanged = function()
                    _zpRefreshHud()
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
        elseif (event == "UNIT_DIED") then
            local deadGUID = ...
            _zpProcessUnitDied(deadGUID)
        elseif (event == "PET_ATTACK_START") then
            _zp_petIsAttacking = true
            local petTargetGUID = _zpGetPetTargetGUID()
            if petTargetGUID then
                _zp_lastPetTargetGUID = petTargetGUID
                _zp_lastPetTargetTime = GetTimePreciseSec()
            end
            if _zp_isDebugMode then
                ns.SendMessageToConsole("PET_ATTACK_START target=" .. tostring(_zp_lastPetTargetGUID or "<none/secret>"))
            end
        elseif (event == "PET_ATTACK_STOP") then
            _zp_petIsAttacking = false
            if _zp_lastPetTargetGUID then
                _zp_lastPetTargetTime = GetTimePreciseSec()
            end
            if _zp_isDebugMode then
                ns.SendMessageToConsole("PET_ATTACK_STOP")
            end
        elseif (event == "UNIT_TARGET") then
            local unit = ...
            if unit == "pet" then
                local petTargetGUID = _zpGetPetTargetGUID()
                if petTargetGUID then
                    _zp_lastPetTargetGUID = petTargetGUID
                    _zp_lastPetTargetTime = GetTimePreciseSec()
                elseif _zp_lastPetTargetGUID then
                    _zp_lastPetTargetTime = GetTimePreciseSec()
                end
                if _zp_isDebugMode then
                    ns.SendMessageToConsole("UNIT_TARGET(pet) target=" .. tostring(petTargetGUID or "<none/secret>"))
                end
            end
        elseif (event == "ENCOUNTER_END") then
            if _zp_isDebugMode then
                ns.SendMessageToConsole("ENCOUNTER_END fired")
            end
            _zpProcessEncounterEnd(...)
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
        ns.PrintStatsToConsole(_zp_trackers.pvp.streak, _zp_trackers.pve.streak)
    elseif cmd == "stats pvp" then
        ns.PrintStatsToConsole(_zp_trackers.pvp.streak, _zp_trackers.pve.streak, "pvp")
    elseif cmd == "stats pve" then
        ns.PrintStatsToConsole(_zp_trackers.pvp.streak, _zp_trackers.pve.streak, "pve")
    elseif cmd == "stats reset" or cmd == "stats reset pvp" or cmd == "stats reset pve" then
        local cat = cmd:match("^stats reset (%a+)$")
        ns.ResetAllTimeStats(cat)
        if cat == "pvp" or cat == "pve" then
            _zp_trackers[cat].prevBestSpree = 0
        else
            _zp_trackers.pvp.prevBestSpree = 0
            _zp_trackers.pve.prevBestSpree = 0
        end
        _zpSaveActiveStreak()
        _zpRefreshHud()
        if ns.RefreshStatsUI then
            ns.RefreshStatsUI()
        end
    elseif cmd == "stats reset session" or cmd == "stats reset session pvp" or cmd == "stats reset session pve" then
        local cat = cmd:match("^stats reset session (%a+)$")
        ns.ResetSessionStats(cat)
        _zpResetPlayer(cat, true)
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
