local addonName, ns = ...

-- The base folder for our audio files
ns.AUDIO_BASE_FOLDER = "Interface\\AddOns\\" .. (addonName or "ZPownage") .. "\\Audio\\"

-- Addon icon texture path
ns.ADDON_ICON_PATH = "Interface\\AddOns\\" .. (addonName or "ZPownage") .. "\\Media\\ZPownage_Icon.tga"

-- A table used as an achievement queue for processing. This guarentees we process achievments in the order they occured.
ns.achievementQueue = {}

ns.ACHIEVEMENT_TYPE = {
    DEAD = 1, DOMINATING = 2, DOUBLE = 3, FIRSTBLOOD = 4, GODLIKE = 5, HOLYSHIT = 6, KILLSPREE = 7, LUDICROUS = 8,
    MEGA = 9, MONSTER = 10, MULTI = 11, PREP4BATTLE = 12, RAMPAGE = 13, ULTRA = 14, UNSTOPPABLE = 15,
    WICKED = 16, BOSSKILL = 17
}

-- Supported WoW sound channels for PlaySoundFile
ns.AUDIO_CHANNELS = { "Master", "SFX", "Dialog", "Ambience" }

-- Content filter category definitions (order used for UI rendering)
ns.CONTENT_FILTER_DEFINITIONS = {
    { key = "battlegrounds", label = "Battlegrounds" },
    { key = "arenas",        label = "Arenas" },
    { key = "dungeons",      label = "Dungeons / Delves" },
    { key = "raids",         label = "Raids" },
    { key = "openWorld",     label = "Open World" }
}

-- Default content filters (matches previous Battleground/Arena Only default)
ns.DEFAULT_CONTENT_FILTERS = {
    battlegrounds = true,
    arenas = true,
    dungeons = false,
    raids = false,
    openWorld = false
}

-- Kill type filter definitions (order used for UI rendering)
ns.KILL_TYPE_FILTER_DEFINITIONS = {
    { key = "players",    label = "Player Kills (PvP)" },
    { key = "nonPlayers", label = "Non-Player Kills (PvE)" }
}

-- Default kill type filters (both PvP and PvE kills tracked by default)
ns.DEFAULT_KILL_TYPE_FILTERS = {
    players = true,
    nonPlayers = true
}

-- Per-event announcement toggle definitions (order used for UI rendering)
ns.EVENT_TOGGLE_DEFINITIONS = {
    { key = "firstBlood",       label = "First Blood" },
    { key = "multiKills",       label = "Multi-Kills" },
    { key = "killingSprees",    label = "Killing Sprees" },
    { key = "death",            label = "Player Death (POWNED!)" },
    { key = "prepareForBattle", label = "Prepare for Battle (BG)" },
    { key = "bossKills",        label = "Boss Kills" }
}

-- Default per-event toggles (all announcement categories enabled by default)
ns.DEFAULT_EVENT_TOGGLES = {
    firstBlood = true,
    multiKills = true,
    killingSprees = true,
    death = true,
    prepareForBattle = true,
    bossKills = true
}

-- Maps each achievement type to its per-event toggle category key
ns.ACHIEVEMENT_EVENT_CATEGORY = {
    [ns.ACHIEVEMENT_TYPE.PREP4BATTLE] = "prepareForBattle",
    [ns.ACHIEVEMENT_TYPE.FIRSTBLOOD]  = "firstBlood",
    [ns.ACHIEVEMENT_TYPE.DOUBLE]      = "multiKills",
    [ns.ACHIEVEMENT_TYPE.MULTI]       = "multiKills",
    [ns.ACHIEVEMENT_TYPE.MEGA]        = "multiKills",
    [ns.ACHIEVEMENT_TYPE.ULTRA]       = "multiKills",
    [ns.ACHIEVEMENT_TYPE.MONSTER]     = "multiKills",
    [ns.ACHIEVEMENT_TYPE.LUDICROUS]   = "multiKills",
    [ns.ACHIEVEMENT_TYPE.HOLYSHIT]    = "multiKills",
    [ns.ACHIEVEMENT_TYPE.KILLSPREE]   = "killingSprees",
    [ns.ACHIEVEMENT_TYPE.RAMPAGE]     = "killingSprees",
    [ns.ACHIEVEMENT_TYPE.DOMINATING]  = "killingSprees",
    [ns.ACHIEVEMENT_TYPE.UNSTOPPABLE] = "killingSprees",
    [ns.ACHIEVEMENT_TYPE.GODLIKE]     = "killingSprees",
    [ns.ACHIEVEMENT_TYPE.WICKED]      = "killingSprees",
    [ns.ACHIEVEMENT_TYPE.DEAD]        = "death",
    [ns.ACHIEVEMENT_TYPE.BOSSKILL]    = "bossKills"
}

-- Default banner appearance and position settings
ns.DEFAULT_BANNER_SETTINGS = {
    audioChannel = "SFX",
    bannerFontSize = 36,
    bannerDuration = 3.0,
    bannerPosition = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 250
    }
}

-- Default mini streak HUD settings
ns.DEFAULT_HUD_SETTINGS = {
    hudEnabled = false,
    hudLocked = false,
    hudPosition = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 180
    }
}

-- Default kill tracking and streak behavior settings
ns.DEFAULT_TRACKING_SETTINGS = {
    multiKillWindow = 4.0,
    resetStreakOnZoneChange = true,
    trackPetKills = true
}

-- Default stats structure (used for both SavedVariables all-time records and runtime session stats)
ns.DEFAULT_STATS = {
    highestSpree = 0,
    highestMultiKill = 0,
    totalKills = 0,
    totalFirstBloods = 0,
    totalGodlikes = 0,
    totalDeaths = 0
}

-- Runtime per-session stats (persists across zone changes, resets on login/reload or manual reset)
-- ns.sessionStats tracks Non-Player (PvE) stats; ns.pvpSessionStats tracks Player (PvP) stats.
ns.sessionStats = {
    highestSpree = 0,
    highestMultiKill = 0,
    totalKills = 0,
    totalFirstBloods = 0,
    totalGodlikes = 0,
    totalDeaths = 0
}

ns.pvpSessionStats = {
    highestSpree = 0,
    highestMultiKill = 0,
    totalKills = 0,
    totalFirstBloods = 0,
    totalGodlikes = 0,
    totalDeaths = 0
}

-- Tier-based RGB colors for achievement banner text
ns.achievementColors = {
    [ns.ACHIEVEMENT_TYPE.PREP4BATTLE] = { r = 0.30, g = 0.85, b = 1.00 }, -- Sky Blue
    [ns.ACHIEVEMENT_TYPE.FIRSTBLOOD]  = { r = 1.00, g = 0.22, b = 0.22 }, -- Scarlet Red
    [ns.ACHIEVEMENT_TYPE.DOUBLE]      = { r = 0.20, g = 1.00, b = 0.20 }, -- Bright Green
    [ns.ACHIEVEMENT_TYPE.MULTI]       = { r = 0.15, g = 0.95, b = 0.45 }, -- Emerald Green
    [ns.ACHIEVEMENT_TYPE.MEGA]        = { r = 0.70, g = 1.00, b = 0.15 }, -- Lime Gold
    [ns.ACHIEVEMENT_TYPE.ULTRA]       = { r = 1.00, g = 0.82, b = 0.00 }, -- Gold
    [ns.ACHIEVEMENT_TYPE.MONSTER]     = { r = 1.00, g = 0.55, b = 0.00 }, -- Orange
    [ns.ACHIEVEMENT_TYPE.LUDICROUS]   = { r = 1.00, g = 0.30, b = 0.05 }, -- Fiery Orange-Red
    [ns.ACHIEVEMENT_TYPE.HOLYSHIT]    = { r = 1.00, g = 0.12, b = 0.12 }, -- Intense Red
    [ns.ACHIEVEMENT_TYPE.KILLSPREE]   = { r = 0.20, g = 1.00, b = 0.20 }, -- Bright Green
    [ns.ACHIEVEMENT_TYPE.RAMPAGE]     = { r = 1.00, g = 0.84, b = 0.00 }, -- Gold
    [ns.ACHIEVEMENT_TYPE.DOMINATING]  = { r = 1.00, g = 0.68, b = 0.00 }, -- Deep Gold
    [ns.ACHIEVEMENT_TYPE.UNSTOPPABLE] = { r = 1.00, g = 0.45, b = 0.00 }, -- Vivid Orange
    [ns.ACHIEVEMENT_TYPE.GODLIKE]     = { r = 1.00, g = 0.22, b = 0.05 }, -- Orange-Red
    [ns.ACHIEVEMENT_TYPE.WICKED]      = { r = 1.00, g = 0.10, b = 0.35 }, -- Blazing Crimson
    [ns.ACHIEVEMENT_TYPE.DEAD]        = { r = 0.85, g = 0.08, b = 0.12 }, -- Crimson
    [ns.ACHIEVEMENT_TYPE.BOSSKILL]    = { r = 0.78, g = 0.35, b = 1.00 }  -- Epic Purple
}

-- A table of text strings to display for player achievements.
ns.achievementDisplayText = {
    [ns.ACHIEVEMENT_TYPE.BOSSKILL] = "BOSS SLAIN!",
    [ns.ACHIEVEMENT_TYPE.DEAD] = "YOU'VE BEEN POWNED!",
    [ns.ACHIEVEMENT_TYPE.DOMINATING] = "DOMINATING!",
    [ns.ACHIEVEMENT_TYPE.DOUBLE] = "DOUBLE KILL!",
    [ns.ACHIEVEMENT_TYPE.FIRSTBLOOD] = "FIRST BLOOD!",
    [ns.ACHIEVEMENT_TYPE.GODLIKE] = "GODLIKE!",
    [ns.ACHIEVEMENT_TYPE.HOLYSHIT] = "**** HOLY SHIT! ****",
    [ns.ACHIEVEMENT_TYPE.KILLSPREE] = "KILLING SPREE!",
    [ns.ACHIEVEMENT_TYPE.LUDICROUS] = "LUDICROUS KILL!",
    [ns.ACHIEVEMENT_TYPE.MEGA] = "MEGA KILL!",
    [ns.ACHIEVEMENT_TYPE.MONSTER] = "MONSTER KILL!",
    [ns.ACHIEVEMENT_TYPE.MULTI] = "MULTI KILL!",
    [ns.ACHIEVEMENT_TYPE.PREP4BATTLE] = "PREPARE FOR BATTLE!",
    [ns.ACHIEVEMENT_TYPE.RAMPAGE] = "RAMPAGE!",
    [ns.ACHIEVEMENT_TYPE.ULTRA] = "ULTRA KILL!",
    [ns.ACHIEVEMENT_TYPE.UNSTOPPABLE] = "UNSTOPPABLE!",
    [ns.ACHIEVEMENT_TYPE.WICKED] = "WICKED SICK!"
}

-- Ordered achievement list for the Settings UI preview dropdown
ns.PREVIEW_ACHIEVEMENT_OPTIONS = {
    { label = "Multi-Kills",                 isTitle = true },
    { value = ns.ACHIEVEMENT_TYPE.DOUBLE,      label = "Double Kill (2)",            killCount = 2 },
    { value = ns.ACHIEVEMENT_TYPE.MULTI,       label = "Multi Kill (3)",             killCount = 3 },
    { value = ns.ACHIEVEMENT_TYPE.MEGA,        label = "Mega Kill (4)",              killCount = 4 },
    { value = ns.ACHIEVEMENT_TYPE.ULTRA,       label = "Ultra Kill (5)",             killCount = 5 },
    { value = ns.ACHIEVEMENT_TYPE.MONSTER,     label = "Monster Kill (6)",           killCount = 6 },
    { value = ns.ACHIEVEMENT_TYPE.LUDICROUS,   label = "Ludicrous Kill (7)",         killCount = 7 },
    { value = ns.ACHIEVEMENT_TYPE.HOLYSHIT,    label = "Holy Shit! (8+)",            killCount = 8 },
    { label = "Killing Sprees",              isTitle = true },
    { value = ns.ACHIEVEMENT_TYPE.KILLSPREE,   label = "Killing Spree (5)",          killCount = 5 },
    { value = ns.ACHIEVEMENT_TYPE.RAMPAGE,     label = "Rampage (10)",               killCount = 10 },
    { value = ns.ACHIEVEMENT_TYPE.DOMINATING,  label = "Dominating (15)",            killCount = 15 },
    { value = ns.ACHIEVEMENT_TYPE.UNSTOPPABLE, label = "Unstoppable (20)",           killCount = 20 },
    { value = ns.ACHIEVEMENT_TYPE.GODLIKE,     label = "Godlike (25)",               killCount = 25 },
    { value = ns.ACHIEVEMENT_TYPE.WICKED,      label = "Wicked Sick (30+)",          killCount = 30 },
    { label = "Special Events",              isTitle = true },
    { value = ns.ACHIEVEMENT_TYPE.FIRSTBLOOD,  label = "First Blood" },
    { value = ns.ACHIEVEMENT_TYPE.PREP4BATTLE, label = "Prepare for Battle (BG)" },
    { value = ns.ACHIEVEMENT_TYPE.BOSSKILL,    label = "Boss Kill", subtext = "Boss Defeated" },
    { value = ns.ACHIEVEMENT_TYPE.DEAD,        label = "You've Been Powned (Death)" }
}