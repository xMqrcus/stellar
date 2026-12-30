local userIdByLicense = {} -- license -> user id
players = {}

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
    local license = getLicense(identifiers)
    if not license then
        deferrals.done("Fejl: Manglende FiveM license")
        return
    end
    deferrals.update("Henter data, vent venligst..")

    local userId = checkUserIds(identifiers)

    local function finalizeDeferrals(status)
        if status == "notAllowlisted" then
            deferrals.done("Ikke allowlisted [UID: " .. userId .. "]")
        elseif type(status) == "table" then
            deferrals.done("\nDu er banned \n[UID: " .. userId .. "]\n Grund: " .. status.banreason .. "\n Banned af: " .. status.bannedby)
        elseif status ~= true then
            deferrals.done("Fejl: Adgang kunne ikke bekræftes [UID: " .. userId .. "]")
        else
            deferrals.update("Tilslutter server [UID: " .. userId .. "]")
            Wait(700)
            deferrals.done()
            if userIdByLicense[license] == nil then
                userIdByLicense[license] = userId
            end
        end
    end

    if userId then
        deferrals.update("Data hentet [UID: " .. userId .. "]")
        Wait(500)
        deferrals.update("Tjekker adgang [UID: " .. userId .. "]")
        local access = checkAccess(identifiers)
        Wait(1200)
        finalizeDeferrals(access)
    else
        deferrals.update("Data ikke fundet, opretter dig i vores system..")
        userId = insertIds(identifiers)
        if userId then
            deferrals.update("Bruger oprettet [UID: " .. userId .. "]")
            Wait(500)
            deferrals.update("Tjekker adgang [UID: " .. userId .. "]")
            local access = checkAccess(identifiers)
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
    local result = MySQL.query.await('SELECT id FROM user WHERE identifier = ?', {license})
    if not result or not next(result) then
        print("Couldn't find identifier in database, attempting to insert")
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
        return nil
    end

    local id = MySQL.insert.await("INSERT INTO user(allowlisted, banned, identifier, ip) VALUES(?, ?, ?, ?)", {false, false, identifier, ip})
    if id then
        print('Added ID and IP to database')
    end
    return id
end

function checkAccess(ids)
    local license = getLicense(ids)
    if not license then
        return false
    end

    local result = MySQL.query.await('SELECT allowlisted, banned, banreason, bannedby FROM user WHERE identifier = ?', {license})
    local user = result and result[1]
    if not user then
        return false
    end

    if cfg.allowlist and user.allowlisted == 0 then
        return "notAllowlisted"
    elseif user.banned == 1 then
        return { banreason = user.banreason, bannedby = user.bannedby }
    end
    return true
end

function getUserId(src)
    local identifiers = GetPlayerIdentifiers(src)
    local license = getLicense(identifiers)
    if not license then
        return false
    end

    -- Players who were online when the resource restarted are not cached
    if userIdByLicense[license] == nil then
        userIdByLicense[license] = checkUserIds(identifiers)
    end
    return userIdByLicense[license] or false
end
