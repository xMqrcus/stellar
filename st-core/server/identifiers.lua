-- There are three permanent ids:
--   playerId     a number for the user, 1 for the first one ever, then 2, 3... (userdata.id)
--   characterId  12 characters A-Z and 0-9 for each character (playerdata.character_id)
--   vehicleId    VH and 10 digits for each vehicle (vehicles.vehicle_id)
-- Use the characterId when saving anything that belongs to a character, the playerId for
-- anything about the user, like bans, and the vehicleId for anything about a vehicle.
local CHARACTERS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
local LENGTH = 12

-- Returns the id as a number, or nil if it can't be a player id.
-- Strict, because the database would read a character id like 3MD41UQDYSID as player 3.
function toPlayerId(value)
    if type(value) == 'string' and not value:find('^[1-9]%d*$') then
        return nil
    end
    local playerId = math.tointeger(tonumber(value))
    return playerId and playerId > 0 and playerId or nil
end

-- Returns the id in uppercase, or nil if it can't be a character id
function toCharacterId(value)
    if type(value) ~= 'string' or #value ~= LENGTH or value:find('%W') then
        return nil
    end
    return value:upper()
end

-- Makes a new id that no character has
function generateCharacterId()
    local characterId
    repeat
        local result = {}
        for i = 1, LENGTH do
            local position = math.random(#CHARACTERS)
            result[i] = CHARACTERS:sub(position, position)
        end
        characterId = table.concat(result)
    until not MySQL.scalar.await('SELECT 1 FROM playerdata WHERE character_id = ?', {characterId})
    debugPrint('id', 'generated character id %s', characterId)
    return characterId
end

-- Returns the id in uppercase, or nil if it can't be a vehicle id
function toVehicleId(value)
    value = type(value) == 'string' and value:upper()
    return value and #value == LENGTH and value:find('^VH%d+$') and value or nil
end

-- Makes a new id that no vehicle has
function generateVehicleId()
    local vehicleId
    repeat
        vehicleId = ('VH%05d%05d'):format(math.random(0, 99999), math.random(0, 99999))
    until not MySQL.scalar.await('SELECT 1 FROM vehicles WHERE vehicle_id = ?', {vehicleId})
    debugPrint('id', 'generated vehicle id %s', vehicleId)
    return vehicleId
end
