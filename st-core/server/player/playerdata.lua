-- Everyone online, by character id. Filled when players join, emptied when they leave.
players = {}

local characterIdBySource = {}

-- Counts changes to offline characters, so a player who joins in the middle of one gets the new data
local offlineWrites = 0
local offlineWritesPending = 0

function deepCopy(value)
    if type(value) ~= 'table' then
        return value
    end
    local result = {}
    for k, v in pairs(value) do
        result[k] = deepCopy(v)
    end
    return result
end

local function readCharacter(characterId)
    waitForInventorySave(characterId)
    local row = MySQL.single.await('SELECT p.user_id, p.name, p.cash, p.bank, p.job, p.job_grade, p.health, p.armour, p.location, p.clothing, p.inventory, u.identifier FROM playerdata p JOIN userdata u ON u.id = p.user_id WHERE p.character_id = ?', {characterId})
    if not row then
        return nil
    end

    local job = getJobInfo(row.job, row.job_grade)
    if not job then
        print(('Character %s has the unknown job %s (grade %s), using the default job'):format(characterId, row.job, row.job_grade))
        job = getJobInfo(cfg.defaultJob.name, cfg.defaultJob.grade)
    end

    return {
        source = false, -- the server id while online
        playerId = row.user_id,
        characterId = characterId,
        license = row.identifier,
        name = row.name,
        money = {
            cash = math.tointeger(tonumber(row.cash)),
            bank = math.tointeger(tonumber(row.bank))
        },
        job = job,
        health = row.health,
        armour = row.armour,
        location = row.location and json.decode(row.location) or false,
        clothing = row.clothing and json.decode(row.clothing) or false,
        inventory = decodeInventory(row.inventory)
    }
end

-- The live data of an online character, or nil if they are offline.
-- Use getPlayerData unless you mean to change it.
function getOnlinePlayer(characterId)
    characterId = toCharacterId(characterId)
    return characterId and players[characterId]
end

function getPlayerBySource(src)
    local characterId = characterIdBySource[tonumber(src)]
    return characterId and players[characterId]
end

-- The character an online player is on, for events and commands that only know the source
function getCharacterId(src)
    local characterId = characterIdBySource[tonumber(src)] or false
    debugPrint('playerdata', 'getCharacterId source %s: %s', src, characterId)
    return characterId
end

-- All character ids that belong to a player id, online or not
function getCharacterIds(playerId)
    playerId = toPlayerId(playerId)
    if not playerId then
        return {}
    end

    local result = {}
    for i, row in ipairs(MySQL.query.await('SELECT character_id FROM playerdata WHERE user_id = ?', {playerId})) do
        result[i] = row.character_id
    end
    debugPrint('playerdata', 'getCharacterIds player id %s: %s', playerId, #result > 0 and table.concat(result, ', ') or 'none')
    return result
end

-- Everything about a character, online or not, or false if it doesn't exist
function getPlayerData(value)
    local characterId = toCharacterId(value)
    if not characterId then
        debugPrint('playerdata', 'getPlayerData: %s is not a character id', value)
        return false
    end

    local online = players[characterId] ~= nil
    local data = deepCopy(players[characterId]) or readCharacter(characterId) or false
    debugPrint('playerdata', 'getPlayerData %s: %s', characterId, online and 'online' or data and 'offline, read from the database' or 'not found')
    return data
end

-- The same for everyone online, by character id
function getAllPlayerData()
    return deepCopy(players)
end

-- Runs an UPDATE for a character that is offline, returns true if it changed anything
function updateOffline(query, parameters)
    offlineWrites = offlineWrites + 1
    offlineWritesPending = offlineWritesPending + 1
    local ok, result = pcall(MySQL.update.await, query, parameters)
    offlineWritesPending = offlineWritesPending - 1
    if not ok then
        error(result, 0)
    end
    debugPrint('playerdata', 'offline update changed %s row(s)', result)
    return result > 0
end

local function loadPlayer(src)
    -- The tables may still be on their way if the server just started
    while not databaseReady do
        Wait(50)
    end

    local playerId = getPlayerId(src)
    local name = GetPlayerName(src)
    if not playerId or not name then
        print('Could not load playerdata for player ' .. src)
        return
    end

    local characterId = MySQL.scalar.await('SELECT character_id FROM playerdata WHERE user_id = ?', {playerId})
    if characterId then
        debugPrint('playerdata', 'player id %s has character %s, loading it', playerId, characterId)
        MySQL.update.await('UPDATE playerdata SET name = ? WHERE character_id = ?', {name, characterId})
    else
        characterId = generateCharacterId()
        MySQL.query.await('INSERT INTO playerdata(user_id, character_id, name, cash, bank, job, job_grade, inventory) VALUES(?, ?, ?, ?, ?, ?, ?, ?)',
            {playerId, characterId, name, cfg.startMoney.cash, cfg.startMoney.bank, cfg.defaultJob.name, cfg.defaultJob.grade, createStartInventory()})
        debugPrint('playerdata', 'first join, created character %s for player id %s', characterId, playerId)
    end

    -- Read again if the character was changed as offline in the meantime
    local player, writesBefore
    repeat
        while offlineWritesPending > 0 do
            Wait(0)
        end
        writesBefore = offlineWrites
        player = readCharacter(characterId)
    until writesBefore == offlineWrites

    -- They may have left, or been loaded already, while the database was working
    if not player or not GetPlayerName(src) or getPlayerBySource(src) then
        debugPrint('playerdata', 'source %s left or was already loaded, skipping', src)
        return
    end

    -- If the old connection is still here, its items may be newer than the ones in the database
    if players[characterId] then
        player.inventory = players[characterId].inventory
    end

    player.source = src
    players[characterId] = player
    characterIdBySource[src] = characterId
    debugPrint('playerdata', 'loaded %s: source %s, character %s, cash %s, bank %s, job %s (grade %s), clothing %s', player.name, src, characterId,
        player.money.cash, player.money.bank, player.job.name, player.job.grade, player.clothing and 'saved' or 'none')
end

AddEventHandler('playerJoining', function()
    loadPlayer(source)
end)

AddEventHandler('playerDropped', function()
    local player = getPlayerBySource(source)
    -- If they already reconnected, the character belongs to the new connection
    if player and player.source == source then
        players[player.characterId] = nil
        debugPrint('playerdata', 'removed character %s, source %s left', player.characterId, source)
    end
    characterIdBySource[source] = nil
end)

-- Players who are already online when the resource restarts
CreateThread(function()
    for _, src in ipairs(GetPlayers()) do
        loadPlayer(tonumber(src))
    end
end)

exports('getCharacterId', getCharacterId)
exports('getCharacterIds', getCharacterIds)
exports('getPlayerData', getPlayerData)
exports('getAllPlayerData', getAllPlayerData)
