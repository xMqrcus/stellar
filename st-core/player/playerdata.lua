-- Everyone online, by character id. Filled when players join, emptied when they leave.
players = {}

local characterIdBySource = {}

-- Counts changes to offline characters, so a player who joins in the middle of one gets the new data
local offlineWrites = 0
local offlineWritesPending = 0

local function copy(value)
    if type(value) ~= 'table' then
        return value
    end
    local result = {}
    for k, v in pairs(value) do
        result[k] = copy(v)
    end
    return result
end

local function readCharacter(characterId)
    local row = MySQL.single.await('SELECT p.id, p.name, p.cash, p.bank, p.job, p.job_grade, p.clothing, u.identifier FROM playerdata p JOIN user u ON u.id = p.id WHERE p.character_id = ?', {characterId})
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
        playerId = row.id,
        characterId = characterId,
        license = row.identifier,
        name = row.name,
        money = {
            cash = math.tointeger(tonumber(row.cash)),
            bank = math.tointeger(tonumber(row.bank))
        },
        job = job,
        clothing = row.clothing and json.decode(row.clothing) or false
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
    return characterIdBySource[tonumber(src)] or false
end

-- All character ids that belong to a player id, online or not
function getCharacterIds(playerId)
    playerId = toPlayerId(playerId)
    if not playerId then
        return {}
    end

    local result = {}
    for i, row in ipairs(MySQL.query.await('SELECT character_id FROM playerdata WHERE id = ?', {playerId})) do
        result[i] = row.character_id
    end
    return result
end

-- Everything about a character, online or not, or false if it doesn't exist
function getPlayerData(characterId)
    characterId = toCharacterId(characterId)
    if not characterId then
        return false
    end
    return copy(players[characterId]) or readCharacter(characterId) or false
end

-- The same for everyone online, by character id
function getAllPlayerData()
    return copy(players)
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

    local characterId = MySQL.scalar.await('SELECT character_id FROM playerdata WHERE id = ?', {playerId})
    if characterId then
        MySQL.update.await('UPDATE playerdata SET name = ? WHERE character_id = ?', {name, characterId})
    else
        characterId = generateCharacterId()
        MySQL.query.await('INSERT INTO playerdata(id, character_id, name, cash, bank, job, job_grade) VALUES(?, ?, ?, ?, ?, ?, ?)',
            {playerId, characterId, name, cfg.startMoney.cash, cfg.startMoney.bank, cfg.defaultJob.name, cfg.defaultJob.grade})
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
        return
    end

    player.source = src
    players[characterId] = player
    characterIdBySource[src] = characterId
end

AddEventHandler('playerJoining', function()
    loadPlayer(source)
end)

AddEventHandler('playerDropped', function()
    local player = getPlayerBySource(source)
    -- If they already reconnected, the character belongs to the new connection
    if player and player.source == source then
        players[player.characterId] = nil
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
