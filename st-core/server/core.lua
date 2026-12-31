local playerIdByLicense = {} -- license -> player id

AddEventHandler("playerConnecting", function(name, setMessage, deferrals)
    local _source = source
    deferrals.defer()

    Wait(0)

    if not _source then
        Wait(100)
        deferrals.done("Fejl: Ugyldig source")
        return
    end

    local identifiers = GetPlayerIdentifiers(_source)
    if not identifiers or #identifiers == 0 then
        deferrals.done("Fejl: Identifikator")
        return
    end

    -- Without a license we can't check allowlist or bans, so never let them in
    debugPrint('connect', '%s is connecting', name)
    local license = getLicense(identifiers)
    if not license then
        debugPrint('connect', '%s was rejected, no license', name)
        deferrals.done("Fejl: Manglende FiveM license")
        return
    end
    deferrals.update("Henter data, vent venligst..")

    -- The tables may still be on their way if the server just started
    while not databaseReady do
        Wait(50)
    end

    local playerId = checkUserIds(identifiers)

    local function finalizeDeferrals(status)
        debugPrint('connect', '%s (player id %s) access: %s', name, playerId, type(status) == 'table' and 'banned' or status)
        if status == "notAllowlisted" then
            deferrals.done("Ikke allowlisted [UID: " .. playerId .. "]")
        elseif type(status) == "table" then
            deferrals.done("\nDu er banned \n[UID: " .. playerId .. "]\n Grund: " .. status.banreason .. "\n Banned af: " .. status.bannedby)
        elseif status ~= true then
            deferrals.done("Fejl: Adgang kunne ikke bekræftes [UID: " .. playerId .. "]")
        else
            deferrals.update("Tilslutter server [UID: " .. playerId .. "]")
            Wait(700)
            deferrals.done()
            playerIdByLicense[license] = playerId
        end
    end

    if playerId then
        deferrals.update("Data hentet [UID: " .. playerId .. "]")
        Wait(500)
        deferrals.update("Tjekker adgang [UID: " .. playerId .. "]")
        local access = checkAccess(playerId)
        Wait(1200)
        finalizeDeferrals(access)
    else
        deferrals.update("Data ikke fundet, opretter dig i vores system..")
        playerId = insertIds(identifiers)
        if playerId then
            deferrals.update("Bruger oprettet [UID: " .. playerId .. "]")
            Wait(500)
            deferrals.update("Tjekker adgang [UID: " .. playerId .. "]")
            local access = checkAccess(playerId)
            Wait(1200)
            finalizeDeferrals(access)
        else
            deferrals.done('Fejl: Manglende FiveM Identifier eller IP, eller brugeren kunne ikke oprettes')
        end
    end
end)

function getLicense(ids)
    for _, v in ipairs(ids) do
        if string.find(v, "license:") then
            return v
        end
    end
    return false
end

function checkUserIds(ids)
    local license = getLicense(ids)
    local result = MySQL.query.await('SELECT id FROM userdata WHERE identifier = ?', {license})
    if not result or not next(result) then
        debugPrint('player', 'no player found for this license')
        return nil
    end
    return result[1].id
end

function insertIds(ids)
    local ip, identifier

    for _, v in ipairs(ids) do
        if string.find(v, "ip:") then
            ip = v
        elseif string.find(v, "license:") then
            identifier = v
        end
    end

    if not identifier or not ip then
        debugPrint('player', 'not created, license found: %s, ip found: %s', identifier ~= nil, ip ~= nil)
        return nil
    end

    local id = MySQL.insert.await("INSERT INTO userdata(allowlisted, banned, identifier, ip) VALUES(?, ?, ?, ?)", {false, false, identifier, ip})
    if id then
        debugPrint('player', 'created player id %s', id)
    end
    return id
end

-- Allowlist and bans belong to the player as a whole, so they count for all their characters.
-- These take the player id and work online and offline.
local function readAccess(playerId)
    playerId = toPlayerId(playerId)
    return playerId and MySQL.single.await('SELECT allowlisted, banned, banreason, bannedby FROM userdata WHERE id = ?', {playerId})
end

local function getBan(user)
    return user.banned == 1 and { banreason = user.banreason, bannedby = user.bannedby }
end

-- Returns the reason and who banned them, or false if they aren't banned
function checkBan(playerId)
    local user = readAccess(playerId)
    local ban = user and getBan(user) or false
    debugPrint('access', 'checkBan player id %s: %s', playerId, not user and 'player not found' or ban and 'banned' or 'not banned')
    return ban
end

function checkAllowlist(playerId)
    local user = readAccess(playerId)
    local allowlisted = user and user.allowlisted ~= 0 or false
    debugPrint('access', 'checkAllowlist player id %s: %s', playerId, not user and 'player not found' or allowlisted)
    return allowlisted
end

-- Returns true, "notAllowlisted", the ban, or false if the player doesn't exist
function checkAccess(playerId)
    local user = readAccess(playerId)
    if not user then
        return false
    end

    if cfg.allowlist and user.allowlisted == 0 then
        return "notAllowlisted"
    end
    return getBan(user) or true
end

-- The player id of someone online, for events and commands that only know the source
function getPlayerId(src)
    local identifiers = GetPlayerIdentifiers(src)
    local license = getLicense(identifiers)
    if not license then
        return false
    end

    -- Players who were online when the resource restarted are not cached
    if playerIdByLicense[license] == nil then
        playerIdByLicense[license] = checkUserIds(identifiers)
    end
    debugPrint('player', 'getPlayerId source %s: %s', src, playerIdByLicense[license] or false)
    return playerIdByLicense[license] or false
end

exports('getPlayerId', getPlayerId)
exports('checkBan', checkBan)
exports('checkAllowlist', checkAllowlist)
