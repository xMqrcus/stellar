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

local accountLabels = { cash = 'Kontanter', bank = 'Bank' }

-- 1234567 becomes 1.234.567
local function formatAmount(amount)
    local text = tostring(amount):reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (text:gsub('^%.', ''))
end

-- Only whole numbers from 0 and up are valid amounts
local function toAmount(value)
    local amount = type(value) == 'number' and math.tointeger(value)
    if amount and amount >= 0 and amount <= MAX_MONEY then
        return amount
    end
    debugPrint('money', 'refused, %s is not a valid amount', value)
    return nil
end

local function changeMoney(characterId, account, change, silent)
    characterId = toCharacterId(characterId)
    if not characterId or not onlineQueries[account] then
        debugPrint('money', 'change refused, invalid character id or account %s', account)
        return false
    end
    if change == 0 then
        return getPlayerData(characterId) ~= false
    end

    local player = getOnlinePlayer(characterId)
    if not player then
        local changed = updateOffline(offlineQueries[account], {change, characterId, change, MAX_MONEY})
        debugPrint('money', '%s (offline) %s %s: %s', characterId, account, change, changed and 'saved' or 'refused, not enough money or character not found')
        return changed
    end

    local balance = player.money[account] + change
    if balance < 0 or balance > MAX_MONEY then
        debugPrint('money', '%s %s %s refused, balance is %s', characterId, account, change, player.money[account])
        if balance < 0 and not silent then
            notifyChange(characterId, 'money', 'Du har ikke penge nok', 'error', accountLabels[account])
        end
        return false
    end
    player.money[account] = balance
    MySQL.update(onlineQueries[account], {change, characterId})
    debugPrint('money', '%s %s %s, balance is now %s', characterId, account, change, balance)
    if not silent then
        notifyChange(characterId, 'money', ('%s%s kr.'):format(change > 0 and '+' or '-', formatAmount(math.abs(change))),
            change > 0 and 'success' or 'info', accountLabels[account])
    end
    return true
end

-- These work online and offline. account is 'cash' or 'bank'.
-- An online player gets a notification about a change, unless silent is true.
function getMoney(characterId, account)
    local player = getOnlinePlayer(characterId) or getPlayerData(characterId)
    local balance = player and player.money[account] or false
    debugPrint('money', 'getMoney %s %s: %s', characterId, account, balance)
    return balance
end

function addMoney(characterId, account, amount, silent)
    amount = toAmount(amount)
    return amount ~= nil and changeMoney(characterId, account, amount, silent)
end

-- Returns false and takes nothing if the character can't afford it
function removeMoney(characterId, account, amount, silent)
    amount = toAmount(amount)
    return amount ~= nil and changeMoney(characterId, account, -amount, silent)
end

function setMoney(characterId, account, amount, silent)
    amount = toAmount(amount)
    if not amount or not onlineQueries[account] or not getPlayerData(characterId) then
        debugPrint('money', 'setMoney %s %s refused, invalid amount, account or character', characterId, account)
        return false
    end

    -- Checked after getPlayerData, because they can join or leave while it reads
    local player = getOnlinePlayer(characterId)
    if player then
        return changeMoney(characterId, account, amount - player.money[account], silent)
    end
    updateOffline(offlineSetQueries[account], {amount, toCharacterId(characterId)})
    debugPrint('money', 'setMoney %s (offline) %s: %s', characterId, account, amount)
    return true
end

exports('getMoney', getMoney)
exports('addMoney', addMoney)
exports('removeMoney', removeMoney)
exports('setMoney', setMoney)
