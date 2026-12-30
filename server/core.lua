local userTable = {}
local userId = nil
local access = {}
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
    deferrals.update("Henter data, vent venligst..")

    local function finalizeDeferrals(status)
        if status == "notAllowlisted" then
            deferrals.done("Ikke allowlisted [UID: " .. userId .. "]")
        elseif type(status) == "table" then
            deferrals.done("\nDu er banned \n[UID: " .. userId .. "]\n Grund: " .. status.banreason .. "\n Banned af: " .. status.bannedby)
        else
            deferrals.update("Tilslutter server [UID: " .. userId .. "]")
            Wait(700)
            deferrals.done()
            local license = getLicense(identifiers)
            userTable[#userTable+1] = {["userid"] = userId, ["license"] = license, ["name"] = name}
        end
    end

    if checkUserIds(identifiers) then
        deferrals.update("Data hentet [UID: " .. userId .. "]")
        Wait(500)
        deferrals.update("Tjekker adgang [UID: " .. userId .. "]")
        access[name] = checkAccess(identifiers)
        Wait(1200)
        finalizeDeferrals(access[name])
    else
        deferrals.update("Data ikke fundet, opretter dig i vores system..")
        if insertIds(identifiers) then 
            deferrals.update("Bruger oprettet [UID: " .. userId .. "]")
            Wait(500)
            deferrals.update("Tjekker adgang [UID: " .. userId .. "]")
            access[name] = checkAccess(identifiers)
            Wait(1200)
            finalizeDeferrals(access[name])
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
    local result = MySQL.query.await('SELECT * FROM user WHERE identifier = ?', {license})
    if not result or not next(result) then
        print("Couldn't find identifier in database, attempting to insert")
        return false
    else
        userId = result[1].id
        return true
    end
    return false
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

    if identifier and ip then
        MySQL.insert("INSERT INTO user(allowlisted, banned, identifier, ip) VALUES(?, ?, ?, ?)", {false, false, identifier, ip})
        local result = MySQL.query.await('SELECT * FROM user WHERE identifier = ?', {identifier})
        if result and result[1] then
            userId = result[1].id
            print('Added ID and IP to database')
            return true
        end
    else
        deferrals.done('Fejl: Manglende FiveM Identifier eller IP')
    end

    return false
end

function checkAccess(ids)
    for _, v in ipairs(ids) do
        if string.find(v, "license:") then
            local result = MySQL.query.await('SELECT * FROM user WHERE identifier = ?', {v})
            if not result or not next(result) then
                return false
            end

            if cfg.allowlist then
                if result[1].allowlisted == 0 then
                    return "notAllowlisted"
                elseif result[1].banned == 1 then
                    return { banreason = result[1].banreason, bannedby = result[1].bannedby }
                end
            else
                if result[1].banned == 1 then
                    return { banreason = result[1].banreason, bannedby = result[1].bannedby }
                end
            end
            return true
        end
    end
    return false
end

function getUserId(src)
    local identifiers = GetPlayerIdentifiers(src)
    local license = getLicense(identifiers)
    for k,v in pairs(userTable) do
        if userTable[k].license == license then
            return userTable[k].userid
        end
    end
    return false
end