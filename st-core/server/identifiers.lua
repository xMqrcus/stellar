-- Every player has two permanent ids:
--   playerId     a number for the person, 1 for the first player ever, then 2, 3... (user.id)
--   characterId  12 characters A-Z and 0-9 for each character (playerdata.character_id)
-- Use the characterId when saving anything that belongs to a character.
local CHARACTERS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
local LENGTH = 12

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
    return characterId
end
