-- The largest whole number that survives the trip through oxmysql
local MAX_MONEY = math.tointeger(2^53 - 1)

-- Queries per account, so an account name never ends up in the SQL itself.
-- They save the difference instead of the new balance, so the result is right
-- even if the database runs two quick changes in the opposite order.
local onlineQueries = {
    cash = 'UPDATE playerdata SET cash = cash + ? WHERE character_id = ?',
    bank = 'UPDATE playerdata SET bank = bank + ? WHERE character_id = ?'
}
-- Offline the database checks the balance itself
local offlineQueries = {
    cash = 'UPDATE playerdata SET cash = cash + ? WHERE character_id = ? AND cash + ? BETWEEN 0 AND ?',
    bank = 'UPDATE playerdata SET bank = bank + ? WHERE character_id = ? AND bank + ? BETWEEN 0 AND ?'
}
local offlineSetQueries = {
    cash = 'UPDATE playerdata SET cash = ? WHERE character_id = ?',
    bank = 'UPDATE playerdata SET bank = ? WHERE character_id = ?'
}

-- Only whole numbers from 0 and up are valid amounts
local function toAmount(amount)
    amount = type(amount) == 'number' and math.tointeger(amount)
    if amount and amount >= 0 and amount <= MAX_MONEY then
        return amount
    end
    return nil
end

local function changeMoney(characterId, account, change)
    characterId = toCharacterId(characterId)
    if not characterId or not onlineQueries[account] then
        return false
    end
    if change == 0 then
        return getPlayerData(characterId) ~= false
    end

    local player = getOnlinePlayer(characterId)
    if not player then
        return updateOffline(offlineQueries[account], {change, characterId, change, MAX_MONEY})
    end

    local balance = player.money[account] + change
    if balance < 0 or balance > MAX_MONEY then
        return false
    end
    player.money[account] = balance
    MySQL.update(onlineQueries[account], {change, characterId})
    return true
end

-- These work online and offline. account is 'cash' or 'bank'.
function getMoney(characterId, account)
    local player = getOnlinePlayer(characterId) or getPlayerData(characterId)
    return player and player.money[account] or false
end

function addMoney(characterId, account, amount)
    amount = toAmount(amount)
    return amount ~= nil and changeMoney(characterId, account, amount)
end

-- Returns false and takes nothing if the character can't afford it
function removeMoney(characterId, account, amount)
    amount = toAmount(amount)
    return amount ~= nil and changeMoney(characterId, account, -amount)
end

function setMoney(characterId, account, amount)
    amount = toAmount(amount)
    if not amount or not onlineQueries[account] or not getPlayerData(characterId) then
        return false
    end

    -- Checked after getPlayerData, because they can join or leave while it reads
    local player = getOnlinePlayer(characterId)
    if player then
        return changeMoney(characterId, account, amount - player.money[account])
    end
    updateOffline(offlineSetQueries[account], {amount, toCharacterId(characterId)})
    return true
end

exports('getMoney', getMoney)
exports('addMoney', addMoney)
exports('removeMoney', removeMoney)
exports('setMoney', setMoney)
