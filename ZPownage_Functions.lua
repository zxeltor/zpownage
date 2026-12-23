local _, ns = ...

local function _zpCopyPosition(pos, defaultPos)
    if type(pos) ~= "table" then
        return {
            point = defaultPos.point,
            relativePoint = defaultPos.relativePoint,
            x = defaultPos.x,
            y = defaultPos.y
        }
    end
    return {
        point = type(pos.point) == "string" and pos.point or defaultPos.point,
        relativePoint = type(pos.relativePoint) == "string" and pos.relativePoint or defaultPos.relativePoint,
        x = type(pos.x) == "number" and pos.x or defaultPos.x,
        y = type(pos.y) == "number" and pos.y or defaultPos.y
    }
end

local function _zpCopyBannerPosition(pos)
    return _zpCopyPosition(pos, ns.DEFAULT_BANNER_SETTINGS.bannerPosition)
end

local function _zpCopyHudPosition(pos)
    return _zpCopyPosition(pos, ns.DEFAULT_HUD_SETTINGS.hudPosition)
end

local function _zpCopyStats(stats)
    local copy = {}
    for statKey, defaultValue in pairs(ns.DEFAULT_STATS) do
        local currentValue = type(stats) == "table" and stats[statKey] or nil
        if type(currentValue) == "number" and currentValue >= 0 then
            copy[statKey] = currentValue
        else
            copy[statKey] = defaultValue
        end
    end
    return copy
end

local function _zpCopyContentFilters(filters, legacyPvpOnly)
    local copy = {}
    if type(filters) == "table" then
        for filterKey, defaultValue in pairs(ns.DEFAULT_CONTENT_FILTERS) do
            if filters[filterKey] ~= nil then
                copy[filterKey] = filters[filterKey] and true or false
            else
                copy[filterKey] = defaultValue
            end
        end
    elseif legacyPvpOnly == false then
        -- Migrate users who had Battleground/Arena Only disabled to track all content
        for filterKey in pairs(ns.DEFAULT_CONTENT_FILTERS) do
            copy[filterKey] = true
        end
    else
        for filterKey, defaultValue in pairs(ns.DEFAULT_CONTENT_FILTERS) do
            copy[filterKey] = defaultValue
        end
    end
    return copy
end

local function _zpCopyKillTypeFilters(filters)
    local copy = {}
    if type(filters) == "table" then
        for filterKey, defaultValue in pairs(ns.DEFAULT_KILL_TYPE_FILTERS) do
            if filters[filterKey] ~= nil then
                copy[filterKey] = filters[filterKey] and true or false
            else
                copy[filterKey] = defaultValue
            end
        end
    else
        for filterKey, defaultValue in pairs(ns.DEFAULT_KILL_TYPE_FILTERS) do
            copy[filterKey] = defaultValue
        end
    end
    return copy
end

local function _zpCopyEventToggles(toggles)
    local copy = {}
    if type(toggles) == "table" then
        for toggleKey, defaultValue in pairs(ns.DEFAULT_EVENT_TOGGLES) do
            if toggles[toggleKey] ~= nil then
                copy[toggleKey] = toggles[toggleKey] and true or false
            else
                copy[toggleKey] = defaultValue
            end
        end
    else
        for toggleKey, defaultValue in pairs(ns.DEFAULT_EVENT_TOGGLES) do
            copy[toggleKey] = defaultValue
        end
    end
    return copy
end

local function _zpNormalizeSettingsTable(settings)
    settings.contentFilters = _zpCopyContentFilters(settings.contentFilters, settings.isProcessPlayerKillsOnly)
    -- Clean up legacy binary PvP-only flag after migration into contentFilters
    settings.isProcessPlayerKillsOnly = nil

    settings.killTypeFilters = _zpCopyKillTypeFilters(settings.killTypeFilters)
    settings.eventToggles = _zpCopyEventToggles(settings.eventToggles)

    -- Migrate legacy numeric genreType (1 = UT, 2 = Duke) to string soundPack ID
    if settings.soundPack == nil and settings.genreType ~= nil then
        settings.soundPack = ns.LEGACY_GENRE_TO_PACK_ID and ns.LEGACY_GENRE_TO_PACK_ID[settings.genreType]
    end
    settings.genreType = nil

    local validPack = ns.GetSoundPack(settings.soundPack)
    if validPack then
        settings.soundPack = validPack.id
    else
        settings.soundPack = ns.DEFAULT_SOUND_PACK_ID
    end

    if settings.bragEmote == nil then
        settings.bragEmote = false
    else
        settings.bragEmote = settings.bragEmote and true or false
    end

    -- Clean up unused legacy brag channel keys removed for Midnight
    settings.bragSay = nil
    settings.bragParty = nil
    settings.bragRaid = nil
    settings.bragBG = nil

    if not ns.TableHasValue(ns.AUDIO_CHANNELS, settings.audioChannel) then
        settings.audioChannel = ns.DEFAULT_BANNER_SETTINGS.audioChannel
    end

    if type(settings.bannerFontSize) ~= "number" then
        settings.bannerFontSize = ns.DEFAULT_BANNER_SETTINGS.bannerFontSize
    else
        settings.bannerFontSize = math.max(18, math.min(72, settings.bannerFontSize))
    end

    if type(settings.bannerDuration) ~= "number" then
        settings.bannerDuration = ns.DEFAULT_BANNER_SETTINGS.bannerDuration
    else
        settings.bannerDuration = math.max(1.0, math.min(6.0, settings.bannerDuration))
    end

    if type(settings.multiKillWindow) ~= "number" then
        settings.multiKillWindow = ns.DEFAULT_TRACKING_SETTINGS.multiKillWindow
    else
        settings.multiKillWindow = math.max(2.0, math.min(8.0, settings.multiKillWindow))
    end

    if settings.resetStreakOnZoneChange == nil then
        settings.resetStreakOnZoneChange = ns.DEFAULT_TRACKING_SETTINGS.resetStreakOnZoneChange
    else
        settings.resetStreakOnZoneChange = settings.resetStreakOnZoneChange and true or false
    end

    if settings.trackPetKills == nil then
        settings.trackPetKills = ns.DEFAULT_TRACKING_SETTINGS.trackPetKills
    else
        settings.trackPetKills = settings.trackPetKills and true or false
    end

    settings.bannerPosition = _zpCopyBannerPosition(settings.bannerPosition)

    if settings.hudEnabled == nil then
        settings.hudEnabled = ns.DEFAULT_HUD_SETTINGS.hudEnabled
    else
        settings.hudEnabled = settings.hudEnabled and true or false
    end

    if settings.hudLocked == nil then
        settings.hudLocked = ns.DEFAULT_HUD_SETTINGS.hudLocked
    else
        settings.hudLocked = settings.hudLocked and true or false
    end

    settings.hudPosition = _zpCopyHudPosition(settings.hudPosition)
end

local function _zpCopySettingsValues(source, target)
    if type(source) ~= "table" or type(target) ~= "table" then return end

    target.contentFilters = _zpCopyContentFilters(source.contentFilters, source.isProcessPlayerKillsOnly)
    target.killTypeFilters = _zpCopyKillTypeFilters(source.killTypeFilters)
    target.eventToggles = _zpCopyEventToggles(source.eventToggles)
    target.soundPack = source.soundPack
    if target.soundPack == nil and source.genreType ~= nil then
        target.genreType = source.genreType
    end
    target.bragEmote = source.bragEmote
    target.audioChannel = source.audioChannel
    target.bannerFontSize = source.bannerFontSize
    target.bannerDuration = source.bannerDuration
    target.multiKillWindow = source.multiKillWindow
    target.resetStreakOnZoneChange = source.resetStreakOnZoneChange
    target.trackPetKills = source.trackPetKills
    target.bannerPosition = _zpCopyBannerPosition(source.bannerPosition)
    target.hudEnabled = source.hudEnabled
    target.hudLocked = source.hudLocked
    target.hudPosition = _zpCopyHudPosition(source.hudPosition)

    _zpNormalizeSettingsTable(target)
end

-- Here we check if our saved variables exist. If not we set defaults.
function ns.InitializeSavedVariables()
    local hadAccountSettings = (type(ZPownage_AccountSettings) == "table")
    local hadCharSettings = (type(ZPownage_table_playersettings) == "table")
    local isFreshInstall = (not hadAccountSettings) and (not hadCharSettings)

    if not hadAccountSettings then
        ZPownage_AccountSettings = {}
        -- Migrate existing per-character settings into account-wide defaults on first upgrade
        if hadCharSettings then
            _zpCopySettingsValues(ZPownage_table_playersettings, ZPownage_AccountSettings)
        end
    end

    if not hadCharSettings then
        ZPownage_table_playersettings = {}
    end

    _zpNormalizeSettingsTable(ZPownage_AccountSettings)
    -- All-time personal records are always stored per character
    ZPownage_AccountSettings.stats = nil
    ZPownage_AccountSettings.pvpStats = nil

    if ZPownage_AccountSettings.disableUpdatePopups == nil then
        ZPownage_AccountSettings.disableUpdatePopups = false
    else
        ZPownage_AccountSettings.disableUpdatePopups = ZPownage_AccountSettings.disableUpdatePopups and true or false
    end

    if isFreshInstall and ns.WHATS_NEW_VERSION then
        -- Brand-new installs should not see the "What's New" popup on first login
        ZPownage_AccountSettings.lastSeenWhatsNewVersion = ns.WHATS_NEW_VERSION
    elseif ZPownage_AccountSettings.lastSeenWhatsNewVersion ~= nil and type(ZPownage_AccountSettings.lastSeenWhatsNewVersion) ~= "string" then
        ZPownage_AccountSettings.lastSeenWhatsNewVersion = nil
    end

    if ZPownage_table_playersettings.useCharacterSettings == nil then
        ZPownage_table_playersettings.useCharacterSettings = false
    else
        ZPownage_table_playersettings.useCharacterSettings = ZPownage_table_playersettings.useCharacterSettings and true or false
    end

    if ZPownage_table_playersettings.hasCharacterProfile == nil then
        ZPownage_table_playersettings.hasCharacterProfile = ZPownage_table_playersettings.useCharacterSettings
    else
        ZPownage_table_playersettings.hasCharacterProfile = ZPownage_table_playersettings.hasCharacterProfile and true or false
    end

    _zpNormalizeSettingsTable(ZPownage_table_playersettings)
    ZPownage_table_playersettings.stats = _zpCopyStats(ZPownage_table_playersettings.stats)
    ZPownage_table_playersettings.pvpStats = _zpCopyStats(ZPownage_table_playersettings.pvpStats)
end

function ns.IsUsingCharacterSettings()
    return ZPownage_table_playersettings ~= nil and ZPownage_table_playersettings.useCharacterSettings == true
end

function ns.IsUpdatePopupsDisabled()
    if type(ZPownage_AccountSettings) ~= "table" then
        ns.InitializeSavedVariables()
    end
    return ZPownage_AccountSettings.disableUpdatePopups == true
end

function ns.SetUpdatePopupsDisabled(disabled)
    if type(ZPownage_AccountSettings) ~= "table" then
        ns.InitializeSavedVariables()
    end
    ZPownage_AccountSettings.disableUpdatePopups = disabled and true or false
    if ns.RefreshWhatsNewUI then
        ns.RefreshWhatsNewUI()
    end
end

function ns.MarkWhatsNewSeen()
    if type(ZPownage_AccountSettings) ~= "table" then
        ns.InitializeSavedVariables()
    end
    if ns.WHATS_NEW_VERSION then
        ZPownage_AccountSettings.lastSeenWhatsNewVersion = ns.WHATS_NEW_VERSION
    end
end

function ns.ShouldShowWhatsNewPopup()
    if not ns.WHATS_NEW_VERSION then
        return false
    end
    if type(ZPownage_AccountSettings) ~= "table" then
        ns.InitializeSavedVariables()
    end
    if ZPownage_AccountSettings.disableUpdatePopups == true then
        return false
    end
    return ZPownage_AccountSettings.lastSeenWhatsNewVersion ~= ns.WHATS_NEW_VERSION
end

function ns.GetSettings()
    if type(ZPownage_AccountSettings) ~= "table" or type(ZPownage_table_playersettings) ~= "table" then
        ns.InitializeSavedVariables()
    end

    if ns.IsUsingCharacterSettings() then
        return ZPownage_table_playersettings
    end
    return ZPownage_AccountSettings
end

function ns.SetUseCharacterSettings(useChar)
    if type(ZPownage_AccountSettings) ~= "table" or type(ZPownage_table_playersettings) ~= "table" then
        ns.InitializeSavedVariables()
    end

    local enabled = useChar and true or false
    if enabled and not ZPownage_table_playersettings.hasCharacterProfile then
        _zpCopySettingsValues(ZPownage_AccountSettings, ZPownage_table_playersettings)
        ZPownage_table_playersettings.hasCharacterProfile = true
    end

    ZPownage_table_playersettings.useCharacterSettings = enabled
    if enabled then
        ns.SendMessageToConsole("Now using PER-CHARACTER settings for this character.")
    else
        ns.SendMessageToConsole("Now using ACCOUNT-WIDE settings.")
    end
end

function ns.CopyAccountToCharacterSettings()
    if type(ZPownage_AccountSettings) ~= "table" or type(ZPownage_table_playersettings) ~= "table" then
        ns.InitializeSavedVariables()
    end

    _zpCopySettingsValues(ZPownage_AccountSettings, ZPownage_table_playersettings)
    ZPownage_table_playersettings.hasCharacterProfile = true
    ns.SendMessageToConsole("Copied account-wide settings to this character.")
end

function ns.CopyCharacterToAccountSettings()
    if type(ZPownage_AccountSettings) ~= "table" or type(ZPownage_table_playersettings) ~= "table" then
        ns.InitializeSavedVariables()
    end

    _zpCopySettingsValues(ZPownage_table_playersettings, ZPownage_AccountSettings)
    ns.SendMessageToConsole("Copied this character's settings to account-wide defaults.")
end

---- Personal records & session stats helpers
function ns.GetAllTimeStats(category)
    if type(ZPownage_table_playersettings) ~= "table" then
        ns.InitializeSavedVariables()
    end
    if category == "pvp" then
        if type(ZPownage_table_playersettings.pvpStats) ~= "table" then
            ZPownage_table_playersettings.pvpStats = _zpCopyStats(nil)
        end
        return ZPownage_table_playersettings.pvpStats
    end
    if type(ZPownage_table_playersettings.stats) ~= "table" then
        ZPownage_table_playersettings.stats = _zpCopyStats(nil)
    end
    return ZPownage_table_playersettings.stats
end

function ns.GetSessionStats(category)
    local target = (category == "pvp") and ns.pvpSessionStats or ns.sessionStats
    if type(target) ~= "table" then
        target = {}
        if category == "pvp" then
            ns.pvpSessionStats = target
        else
            ns.sessionStats = target
        end
    end
    for statKey, defaultValue in pairs(ns.DEFAULT_STATS) do
        if type(target[statKey]) ~= "number" then
            target[statKey] = defaultValue
        end
    end
    return target
end

function ns.RecordKillStat(currentSpreeCount, category)
    local session = ns.GetSessionStats(category)
    local allTime = ns.GetAllTimeStats(category)

    session.totalKills = session.totalKills + 1
    allTime.totalKills = allTime.totalKills + 1

    if currentSpreeCount > session.highestSpree then
        session.highestSpree = currentSpreeCount
    end
    if currentSpreeCount > allTime.highestSpree then
        allTime.highestSpree = currentSpreeCount
    end
end

function ns.RecordMultiKillStat(multiKillCount, category)
    if type(multiKillCount) ~= "number" or multiKillCount < 2 then return end

    local session = ns.GetSessionStats(category)
    local allTime = ns.GetAllTimeStats(category)

    if multiKillCount > session.highestMultiKill then
        session.highestMultiKill = multiKillCount
    end
    if multiKillCount > allTime.highestMultiKill then
        allTime.highestMultiKill = multiKillCount
    end
end

function ns.RecordFirstBloodStat(category)
    local session = ns.GetSessionStats(category)
    local allTime = ns.GetAllTimeStats(category)

    session.totalFirstBloods = session.totalFirstBloods + 1
    allTime.totalFirstBloods = allTime.totalFirstBloods + 1
end

function ns.RecordGodlikeStat(category)
    local session = ns.GetSessionStats(category)
    local allTime = ns.GetAllTimeStats(category)

    session.totalGodlikes = session.totalGodlikes + 1
    allTime.totalGodlikes = allTime.totalGodlikes + 1
end

function ns.RecordDeathStat(category)
    local session = ns.GetSessionStats(category)
    local allTime = ns.GetAllTimeStats(category)

    session.totalDeaths = session.totalDeaths + 1
    allTime.totalDeaths = allTime.totalDeaths + 1
end

local function _zpClearStatsTable(statsTable)
    for statKey, defaultValue in pairs(ns.DEFAULT_STATS) do
        statsTable[statKey] = defaultValue
    end
end

function ns.ResetSessionStats(category)
    if category == "pvp" then
        _zpClearStatsTable(ns.GetSessionStats("pvp"))
        ns.SendMessageToConsole("Player (PvP) session stats and current streak have been reset.")
    elseif category == "pve" then
        _zpClearStatsTable(ns.GetSessionStats("pve"))
        ns.SendMessageToConsole("Non-Player (PvE) session stats and current streak have been reset.")
    else
        _zpClearStatsTable(ns.GetSessionStats("pvp"))
        _zpClearStatsTable(ns.GetSessionStats("pve"))
        ns.SendMessageToConsole("All session stats and current streaks (PvP & PvE) have been reset.")
    end
end

function ns.ResetAllTimeStats(category)
    if category == "pvp" then
        _zpClearStatsTable(ns.GetAllTimeStats("pvp"))
        ns.SendMessageToConsole("Player (PvP) all-time personal records have been reset.")
    elseif category == "pve" then
        _zpClearStatsTable(ns.GetAllTimeStats("pve"))
        ns.SendMessageToConsole("Non-Player (PvE) all-time personal records have been reset.")
    else
        _zpClearStatsTable(ns.GetAllTimeStats("pvp"))
        _zpClearStatsTable(ns.GetAllTimeStats("pve"))
        ns.SendMessageToConsole("All-time personal records (PvP & PvE) have been reset.")
    end
end

local function _zpPrintCategoryStats(headerText, streak, category)
    local session = ns.GetSessionStats(category)
    local allTime = ns.GetAllTimeStats(category)
    local currentStreak = tonumber(streak) or 0

    ns.SendMessageToConsole(headerText)
    ns.SendMessageToConsole("  Current Streak: |cffffffff" .. currentStreak .. "|r")
    ns.SendMessageToConsole("  Highest Spree: |cffffffff" .. session.highestSpree .. "|r (Session) / |cffffd700" .. allTime.highestSpree .. "|r (All-Time)")
    ns.SendMessageToConsole("  Highest Multi-Kill: |cffffffff" .. session.highestMultiKill .. "|r (Session) / |cffffd700" .. allTime.highestMultiKill .. "|r (All-Time)")
    ns.SendMessageToConsole("  Total Kills: |cffffffff" .. session.totalKills .. "|r (Session) / |cffffd700" .. allTime.totalKills .. "|r (All-Time)")
    ns.SendMessageToConsole("  First Bloods: |cffffffff" .. session.totalFirstBloods .. "|r (Session) / |cffffd700" .. allTime.totalFirstBloods .. "|r (All-Time)")
    ns.SendMessageToConsole("  Godlikes: |cffffffff" .. session.totalGodlikes .. "|r (Session) / |cffffd700" .. allTime.totalGodlikes .. "|r (All-Time)")
    ns.SendMessageToConsole("  Deaths: |cffffffff" .. session.totalDeaths .. "|r (Session) / |cffffd700" .. allTime.totalDeaths .. "|r (All-Time)")
end

function ns.PrintStatsToConsole(pvpStreak, pveStreak, filterCategory)
    if filterCategory == "pvp" then
        _zpPrintCategoryStats("|cff55bbff--- Player Kills (PvP) Stats ---|r", pvpStreak, "pvp")
    elseif filterCategory == "pve" then
        _zpPrintCategoryStats("|cff33ff33--- Non-Player Kills (PvE) Stats ---|r", pveStreak, "pve")
    else
        _zpPrintCategoryStats("|cff55bbff--- Player Kills (PvP) Stats ---|r", pvpStreak, "pvp")
        _zpPrintCategoryStats("|cff33ff33--- Non-Player Kills (PvE) Stats ---|r", pveStreak, "pve")
    end
    ns.SendMessageToConsole("|cffaaaaaaTip: Use /zp stats [pvp|pve], /zp stats reset [pvp|pve], or /zp stats reset session [pvp|pve].|r")
end

---- Functions to simplifying table usage
function ns.GetTableLength(t)
    local count = 0
    for _ in pairs(t) do count = count + 1 end
    return count
end

function ns.TableHasValue(tab, val)
    for index, value in ipairs(tab) do
        if value == val then
            return true
        end
    end
    return false
end

function ns.InsertValueIntoTable(tab, val)
    table.insert(tab, val)
end

function ns.RemoveValueFromTableByIndex(tab, index)
    return table.remove(tab, index)
end

function ns.RemoveValueFromTableByValue(tab, val)
    for index, value in ipairs(tab) do
        if value == val then
            return table.remove(tab, index)
        end
    end
end

-- A simple function to send a messages to the console with "ZPownage: " pre-pended to it.
function ns.SendMessageToConsole(message)
    if message ~= "" then
        print("ZPownage: " .. message)
    end
end

    -- A function used to send our brag messages
function ns.SendMessageToChat(message)
    local settings = ns.GetSettings()
    if settings.bragEmote then
        local chatType = "EMOTE"
        message = "got a " .. message
        C_ChatInfo.SendChatMessage(message, chatType)
    end
end

---- Per-event toggle helpers
function ns.IsEventToggleEnabled(eventKey)
    local settings = ns.GetSettings()
    local toggles = settings and settings.eventToggles
    if type(toggles) ~= "table" then
        return true
    end
    if toggles[eventKey] == nil then
        return true
    end
    return toggles[eventKey] == true
end

function ns.IsAchievementEventEnabled(achievementType)
    if achievementType == nil then return false end
    local eventKey = ns.ACHIEVEMENT_EVENT_CATEGORY and ns.ACHIEVEMENT_EVENT_CATEGORY[achievementType]
    if not eventKey then
        return true
    end
    return ns.IsEventToggleEnabled(eventKey)
end

function ns.SetAllEventToggles(enabled)
    local settings = ns.GetSettings()
    local toggles = settings.eventToggles
    if type(toggles) ~= "table" then
        toggles = _zpCopyEventToggles(nil)
        settings.eventToggles = toggles
    end

    local value = enabled and true or false
    for toggleKey in pairs(ns.DEFAULT_EVENT_TOGGLES) do
        toggles[toggleKey] = value
    end

    if ns.RefreshSettingsUI then
        ns.RefreshSettingsUI()
    end
end

---- Content filter helpers
function ns.GetCurrentContentCategory()
    local _, instanceType = GetInstanceInfo()
    if instanceType == "pvp" then
        return "battlegrounds"
    elseif instanceType == "arena" then
        return "arenas"
    elseif instanceType == "party" or instanceType == "scenario" then
        return "dungeons"
    elseif instanceType == "raid" then
        return "raids"
    end
    return "openWorld"
end

function ns.IsCurrentContentEnabled()
    local settings = ns.GetSettings()
    local filters = settings and settings.contentFilters
    if type(filters) ~= "table" then
        return true
    end
    local category = ns.GetCurrentContentCategory()
    return filters[category] == true
end

---- Kill type filter helpers
function ns.IsKillTypeEnabled(category)
    local settings = ns.GetSettings()
    local filters = settings and settings.killTypeFilters
    if type(filters) ~= "table" then
        return true
    end
    if category == "pvp" then
        return filters.players ~= false
    end
    return filters.nonPlayers ~= false
end

function ns.IsPetKillTrackingEnabled()
    local settings = ns.GetSettings()
    return settings == nil or settings.trackPetKills ~= false
end

function ns.GetDefaultCategoryForCurrentContent()
    local content = ns.GetCurrentContentCategory()
    if content == "battlegrounds" or content == "arenas" then
        return "pvp"
    end
    return "pve"
end

function ns.IsPvpOnlyPresetActive()
    local settings = ns.GetSettings()
    local filters = settings and settings.contentFilters
    if type(filters) ~= "table" then
        return false
    end
    return filters.battlegrounds == true
        and filters.arenas == true
        and filters.dungeons == false
        and filters.raids == false
        and filters.openWorld == false
end

function ns.ApplyContentFilterPreset(preset)
    local settings = ns.GetSettings()
    local filters = settings.contentFilters
    if type(filters) ~= "table" then
        filters = _zpCopyContentFilters(nil)
        settings.contentFilters = filters
    end

    if preset == "pvp" then
        filters.battlegrounds = true
        filters.arenas = true
        filters.dungeons = false
        filters.raids = false
        filters.openWorld = false
    elseif preset == "all" then
        for filterKey in pairs(ns.DEFAULT_CONTENT_FILTERS) do
            filters[filterKey] = true
        end
    elseif preset == "none" then
        for filterKey in pairs(ns.DEFAULT_CONTENT_FILTERS) do
            filters[filterKey] = false
        end
    end

    if ns.RefreshSettingsUI then
        ns.RefreshSettingsUI()
    end
end

-- Function used to toggle between PvP Only (BGs/Arenas) and All Content presets
function ns.TogglePvpOnlyPreset()
    if ns.IsPvpOnlyPresetActive() then
        ns.ApplyContentFilterPreset("all")
        ns.SendMessageToConsole("Content filters set to ALL CONTENT")
    else
        ns.ApplyContentFilterPreset("pvp")
        ns.SendMessageToConsole("Content filters set to PVP ONLY (Battlegrounds & Arenas)")
    end
end

-- Function used to send console usage information to the console
function ns.SendUsageToConsole()
    ns.SendMessageToConsole("Usage ..")
    ns.SendMessageToConsole("/zp reset  'Reset unit kills'")
    ns.SendMessageToConsole("/zp pvp    'Toggle between PvP Only (BGs/Arenas) and All Content filters'")
    ns.SendMessageToConsole("/zp test   'Test achievement display and audio playback'")
    ns.SendMessageToConsole("/zp move   'Toggle unlocking the achievement banner for dragging'")
    ns.SendMessageToConsole("/zp hud    'Toggle the mini streak HUD (also: /zp hud lock, /zp hud reset)'")
    ns.SendMessageToConsole("/zp stats    'Show PvP & PvE stats (also: /zp stats pvp|pve, /zp stats reset [pvp|pve])'")
    ns.SendMessageToConsole("/zp whatsnew 'Show What's New update information'")
    ns.SendMessageToConsole("/zp          'Show addon settings UI and usage'")
end