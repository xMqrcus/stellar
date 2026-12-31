-- Health, armour and location. The client sends them together with the clothing.

local function toNumber(value, min, max)
    -- The comparison is also false for NaN
    return type(value) == 'number' and value >= min and value <= max and value or nil
end

-- Returns a clean { x, y, z, h } with two decimals, or nil if it isn't a location
function toLocation(value)
    if type(value) ~= 'table' then
        return nil
    end
    local location = {}
    for _, key in ipairs({ 'x', 'y', 'z', 'h' }) do
        local number = toNumber(value[key] or key == 'h' and 0.0, -20000, 20000)
        if not number then
            return nil
        end
        location[key] = math.floor(number * 100 + 0.5) / 100
    end
    return location
end

-- What the client needs to put a player back the way they were. location is false for a new character.
function getStatus(player)
    return { health = player.health, armour = player.armour, location = player.location }
end

RegisterNetEvent('nex_server:savePlayerStatus')
AddEventHandler('nex_server:savePlayerStatus', function(data)
    local player = getPlayerBySource(source)
    local health = type(data) == 'table' and toNumber(data.health, 1, 1000)
    local armour = health and toNumber(data.armour, 0, 100)
    local location = armour and toLocation(data.location)
    if not player or not location then
        debugPrint('status', 'status from source %s not saved, playerdata not loaded or invalid data', source)
        return
    end

    player.health, player.armour, player.location = math.floor(health), math.floor(armour), location
    MySQL.update('UPDATE playerdata SET health = ?, armour = ?, location = ? WHERE character_id = ?',
        {player.health, player.armour, json.encode(location), player.characterId})
    debugPrint('status', 'saved status for character %s: health %s, armour %s', player.characterId, player.health, player.armour)
end)
