-- Everyone online, by server id. Filled when players join, emptied when they leave.
players = {}

-- The player's live data. Use getPlayerData unless you mean to change it.
function getPlayer(src)
    return players[tonumber(src)]
end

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

-- Everything about one player: source, id, license, name, money, job and clothing
function getPlayerData(src)
    local player = getPlayer(src)
    return player and copy(player) or false
end

-- The same for everyone online, by server id
function getAllPlayerData()
    return copy(players)
end

local function loadPlayer(src)
    -- The tables may still be on their way if the server just started
    while not databaseReady do
        Wait(50)
    end

    local id = getUserId(src)
    local name = GetPlayerName(src)
    if not id or not name then
        print('Could not load playerdata for player ' .. src)
        return
    end

    -- Creates the row on the first join, after that it only updates the name
    MySQL.query.await('INSERT INTO playerdata(id, name, cash, bank, job, job_grade) VALUES(?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name)',
        {id, name, cfg.startMoney.cash, cfg.startMoney.bank, cfg.defaultJob.name, cfg.defaultJob.grade})
    local row = MySQL.single.await('SELECT cash, bank, job, job_grade, clothing FROM playerdata WHERE id = ?', {id})

    -- They may have left, or been loaded already, while the database was working
    if not row or not GetPlayerName(src) or players[src] then
        return
    end

    local job = getJobInfo(row.job, row.job_grade)
    if not job then
        print(('UID %s has the unknown job %s (grade %s), using the default job'):format(id, row.job, row.job_grade))
        job = getJobInfo(cfg.defaultJob.name, cfg.defaultJob.grade)
    end

    players[src] = {
        source = src,
        id = id,
        license = getLicense(GetPlayerIdentifiers(src)),
        name = name,
        money = {
            cash = math.tointeger(tonumber(row.cash)),
            bank = math.tointeger(tonumber(row.bank))
        },
        job = job,
        clothing = row.clothing and json.decode(row.clothing) or false
    }
end

AddEventHandler('playerJoining', function()
    loadPlayer(source)
end)

AddEventHandler('playerDropped', function()
    players[source] = nil
end)

-- Players who are already online when the resource restarts
CreateThread(function()
    for _, src in ipairs(GetPlayers()) do
        loadPlayer(tonumber(src))
    end
end)

exports('getPlayerData', getPlayerData)
exports('getAllPlayerData', getAllPlayerData)
