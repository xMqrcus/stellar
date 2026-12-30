-- The largest whole number that survives the trip through oxmysql
local MAX_MONEY = 2^53 - 1

-- Queries per account, so an account name never ends up in the SQL itself
local updateQueries = {
    cash = 'UPDATE playerdata SET cash = cash + ? WHERE id = ?',
    bank = 'UPDATE playerdata SET bank = bank + ? WHERE id = ?'
}

-- Only whole numbers from 0 and up are valid amounts
local function toAmount(amount)
    amount = type(amount) == 'number' and math.tointeger(amount)
    if amount and amount >= 0 and amount <= MAX_MONEY then
        return amount
    end
    return nil
end

-- Saves the difference instead of the new balance, so the result is right
-- even if the database runs two quick changes in the opposite order
local function changeMoney(player, account, change)
    local balance = player.money[account] + change
    if balance < 0 or balance > MAX_MONEY then
        return false
    end

    player.money[account] = balance
    if change ~= 0 then
        MySQL.update(updateQueries[account], {change, player.id})
    end
    return true
end

-- account is 'cash' or 'bank' in all of these
function getMoney(src, account)
    local player = getPlayer(src)
    return player and player.money[account] or false
end

function addMoney(src, account, amount)
    local player = getPlayer(src)
    amount = toAmount(amount)
    if not player or not amount or not updateQueries[account] then
        return false
    end
    return changeMoney(player, account, amount)
end

-- Returns false and takes nothing if the player can't afford it
function removeMoney(src, account, amount)
    local player = getPlayer(src)
    amount = toAmount(amount)
    if not player or not amount or not updateQueries[account] then
        return false
    end
    return changeMoney(player, account, -amount)
end

function setMoney(src, account, amount)
    local player = getPlayer(src)
    amount = toAmount(amount)
    if not player or not amount or not updateQueries[account] then
        return false
    end
    return changeMoney(player, account, amount - player.money[account])
end

exports('getMoney', getMoney)
exports('addMoney', addMoney)
exports('removeMoney', removeMoney)
exports('setMoney', setMoney)
