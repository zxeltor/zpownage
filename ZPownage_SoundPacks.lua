local _, ns = ...

--------------------------------------------------------------------------------
-- Sound Pack Registry
--
-- To add a new announcer pack:
--   1. Place audio files in Audio\<PackFolder>\
--   2. Call ns.RegisterSoundPack({ id = "...", name = "...", ... }) below
--      (or in a separate file listed after this one in ZPownage.toc).
--
-- No changes to playback, settings validation, or UI code are required.
--------------------------------------------------------------------------------

ns.DEFAULT_SOUND_PACK_ID = "ut"

-- Maps legacy numeric settings.genreType values to string sound pack IDs
ns.LEGACY_GENRE_TO_PACK_ID = {
    [1] = "ut",
    [2] = "duke"
}

ns.soundPacks = {}
ns.soundPackOrder = {}

local function _zpResolveSoundPath(baseFolder, soundRef)
    if type(soundRef) == "number" then
        -- Allow WoW numeric FileDataIDs directly
        return soundRef
    end
    if type(soundRef) ~= "string" or soundRef == "" then
        return nil
    end

    -- Preserve full WoW paths if already qualified
    if string.find(soundRef, "^Interface\\") or string.find(soundRef, "^Sound\\") then
        return soundRef
    end

    local prefix = (ns.AUDIO_BASE_FOLDER or "Interface\\AddOns\\ZPownage\\Audio\\") .. (baseFolder or "")
    return prefix .. soundRef
end

function ns.RegisterSoundPack(pack)
    if type(pack) ~= "table" then return nil end
    if type(pack.id) ~= "string" or pack.id == "" then return nil end
    if type(pack.name) ~= "string" or pack.name == "" then return nil end
    if type(pack.sounds) ~= "table" then return nil end

    local packId = string.lower(pack.id)
    local baseFolder = type(pack.baseFolder) == "string" and pack.baseFolder or ""
    local resolvedSounds = {}

    for achievementType, soundRef in pairs(pack.sounds) do
        local resolved = _zpResolveSoundPath(baseFolder, soundRef)
        if resolved ~= nil then
            resolvedSounds[achievementType] = resolved
        end
    end

    local record = {
        id = packId,
        name = pack.name,
        description = type(pack.description) == "string" and pack.description or "",
        baseFolder = baseFolder,
        fallbackPack = type(pack.fallbackPack) == "string" and string.lower(pack.fallbackPack) or nil,
        sounds = resolvedSounds
    }

    if ns.soundPacks[packId] == nil then
        table.insert(ns.soundPackOrder, packId)
    end
    ns.soundPacks[packId] = record

    return record
end

function ns.GetSoundPack(packId)
    if type(packId) ~= "string" then return nil end
    return ns.soundPacks[string.lower(packId)]
end

function ns.GetSoundPackOrDefault(packId)
    return ns.GetSoundPack(packId) or ns.soundPacks[ns.DEFAULT_SOUND_PACK_ID]
end

function ns.GetSoundPackList()
    local list = {}
    for _, packId in ipairs(ns.soundPackOrder) do
        local pack = ns.soundPacks[packId]
        if pack then
            table.insert(list, pack)
        end
    end
    return list
end

function ns.GetSoundPackDropdownOptions()
    local options = {}
    for _, pack in ipairs(ns.GetSoundPackList()) do
        table.insert(options, {
            value = pack.id,
            label = pack.name
        })
    end
    return options
end

function ns.GetSoundFile(packId, achievementType)
    if achievementType == nil then return nil end

    local visited = {}
    local pack = ns.GetSoundPackOrDefault(packId)

    while pack and not visited[pack.id] do
        visited[pack.id] = true
        local sound = pack.sounds and pack.sounds[achievementType]
        if sound ~= nil then
            return sound
        end
        pack = pack.fallbackPack and ns.GetSoundPack(pack.fallbackPack) or nil
    end

    return nil
end

--------------------------------------------------------------------------------
-- Built-in Sound Packs
--------------------------------------------------------------------------------

ns.RegisterSoundPack({
    id = "ut",
    name = "Unreal Tournament",
    description = "Classic Unreal Tournament announcer callouts.",
    baseFolder = "",
    sounds = {
        [ns.ACHIEVEMENT_TYPE.BOSSKILL]    = "flawlessvictory.mp3",
        [ns.ACHIEVEMENT_TYPE.DEAD]        = "pacmandies.mp3",
        [ns.ACHIEVEMENT_TYPE.DOMINATING]  = "dominating.mp3",
        [ns.ACHIEVEMENT_TYPE.DOUBLE]      = "doublekill.mp3",
        [ns.ACHIEVEMENT_TYPE.FIRSTBLOOD]  = "firstblood.mp3",
        [ns.ACHIEVEMENT_TYPE.GODLIKE]     = "godlike.mp3",
        [ns.ACHIEVEMENT_TYPE.HOLYSHIT]    = "holyshit.mp3",
        [ns.ACHIEVEMENT_TYPE.KILLSPREE]   = "killingspree.mp3",
        [ns.ACHIEVEMENT_TYPE.LUDICROUS]   = "ludicrouskill.mp3",
        [ns.ACHIEVEMENT_TYPE.MEGA]        = "megakill.mp3",
        [ns.ACHIEVEMENT_TYPE.MONSTER]     = "monsterkill.mp3",
        [ns.ACHIEVEMENT_TYPE.MULTI]       = "multikill.mp3",
        [ns.ACHIEVEMENT_TYPE.PREP4BATTLE] = "prepareforbattle.mp3",
        [ns.ACHIEVEMENT_TYPE.RAMPAGE]     = "rampage.mp3",
        [ns.ACHIEVEMENT_TYPE.ULTRA]       = "ultrakill.mp3",
        [ns.ACHIEVEMENT_TYPE.UNSTOPPABLE] = "unstoppable.mp3",
        [ns.ACHIEVEMENT_TYPE.WICKED]      = "wickedsick.mp3"
    }
})

ns.RegisterSoundPack({
    id = "duke",
    name = "Duke Nukem",
    description = "Classic Duke Nukem one-liner callouts.",
    baseFolder = "Duke\\",
    fallbackPack = "ut",
    sounds = {
        [ns.ACHIEVEMENT_TYPE.BOSSKILL]    = "DamnImGood.mp3",
        [ns.ACHIEVEMENT_TYPE.DEAD]        = "DukeDeath.mp3",
        [ns.ACHIEVEMENT_TYPE.DOMINATING]  = "ThatsWhatICallReducingHeadCount.mp3",
        [ns.ACHIEVEMENT_TYPE.DOUBLE]      = "DoubleYourPleasure.mp3",
        [ns.ACHIEVEMENT_TYPE.FIRSTBLOOD]  = "Finally.mp3",
        [ns.ACHIEVEMENT_TYPE.GODLIKE]     = "IveGotBallsOfSteel.mp3",
        [ns.ACHIEVEMENT_TYPE.HOLYSHIT]    = "HolyShit.mp3",
        [ns.ACHIEVEMENT_TYPE.KILLSPREE]   = "ComeGetSome.mp3",
        [ns.ACHIEVEMENT_TYPE.LUDICROUS]   = "LetGodSortThemOut.mp3",
        [ns.ACHIEVEMENT_TYPE.MEGA]        = "WhatAMess.mp3",
        [ns.ACHIEVEMENT_TYPE.MONSTER]     = "IMustBeDreaming.mp3",
        [ns.ACHIEVEMENT_TYPE.MULTI]       = "Nasty.mp3",
        [ns.ACHIEVEMENT_TYPE.PREP4BATTLE] = "ItsAssKickingTime.mp3",
        [ns.ACHIEVEMENT_TYPE.RAMPAGE]     = "ItsAllInTheReflexes.mp3",
        [ns.ACHIEVEMENT_TYPE.ULTRA]       = "RestInPieces.mp3",
        [ns.ACHIEVEMENT_TYPE.UNSTOPPABLE] = "PHDInKickingAss.mp3",
        [ns.ACHIEVEMENT_TYPE.WICKED]      = "DamnImGood.mp3"
    }
})
