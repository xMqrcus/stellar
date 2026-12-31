-- An inventory is a table of items by slot: { [1] = { name = 'water', amount = 2, info = nil } }
-- info is a table with extra data for that item, like a serial number.
--
-- Online players have theirs in memory, so reading it never touches the database.
-- A change only sends the changed slots to the player, and only while they have it open.

local SAVE_QUERY = 'UPDATE playerdata SET inventory = ? WHERE character_id = ?'

local pendingSaves = {}   -- character id -> the save that is running
local offlineChanges = {} -- character id -> true while an offline inventory is being changed
local viewers = {}        -- source -> true while they have their inventory open

-- Items that were removed from cfg/items.lua stay in the inventory, but weigh nothing and don't stack
local function getWeight(name)
    local item = cfg.items[name]
    return item and item.weight or 0
end

local function getStackSize(name)
    local item = cfg.items[name]
    return item and item.stack or 1
end

-- Only whole numbers from 1 and up are valid amounts and slots
local function toCount(value)
    local count = type(value) == 'number' and math.tointeger(value)
    return count and count > 0 and count or nil
end

local function isSame(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' then
        return a == b
    end
    for k, v in pairs(a) do
        if not isSame(v, b[k]) then
            return false
        end
    end
    for k in pairs(b) do
        if a[k] == nil then
            return false
        end
    end
    return true
end

local function countItems(items, name)
    local count = 0
    for _, item in pairs(items) do
        if item.name == name then
            count = count + item.amount
        end
    end
    return count
end

-- Saved as a list, because JSON can't have empty slots in the middle
local function encodeInventory(items)
    local list = {}
    for slot, item in pairs(items) do
        list[#list + 1] = { slot = slot, name = item.name, amount = item.amount, info = item.info }
    end
    return json.encode(list)
end

function decodeInventory(value)
    local items = {}
    for _, item in ipairs(value and json.decode(value) or {}) do
        items[item.slot] = { name = item.name, amount = item.amount, info = item.info }
    end
    return items
end

-- Finds room for an item. Returns how many go in each slot, or nil and the reason if it doesn't all fit.
local function findRoom(items, name, amount, info)
    local weight = amount * getWeight(name)
    for _, item in pairs(items) do
        weight = weight + item.amount * getWeight(item.name)
    end
    if weight > cfg.inventory.maxWeight then
        return nil, 'too heavy'
    end

    local room, stackSize = {}, getStackSize(name)
    local function fill(slot, space)
        if amount > 0 and space > 0 then
            room[slot] = math.min(amount, space)
            amount = amount - room[slot]
        end
    end

    -- Stacks they already have first, then empty slots
    for slot = 1, cfg.inventory.slots do
        local item = items[slot]
        if item and item.name == name and isSame(item.info, info) then
            fill(slot, stackSize - item.amount)
        end
    end
    for slot = 1, cfg.inventory.slots do
        if not items[slot] then
            fill(slot, stackSize)
        end
    end

    if amount > 0 then
        return nil, 'no free slots'
    end
    return room
end

-- These change the items and return the slots they changed, or change nothing and return nil and the reason

local function addTo(items, name, amount, info)
    local room, reason = findRoom(items, name, amount, info)
    if not room then
        return nil, reason
    end
    for slot, added in pairs(room) do
        if items[slot] then
            items[slot].amount = items[slot].amount + added
        else
            items[slot] = { name = name, amount = added, info = deepCopy(info) }
        end
    end
    return room
end

local function removeFrom(items, name, amount, onlySlot)
    local slots, available = {}, 0
    for slot, item in pairs(items) do
        if item.name == name and (not onlySlot or slot == onlySlot) then
            slots[#slots + 1] = slot
            available = available + item.amount
        end
    end
    if available < amount then
        return nil, 'not enough'
    end

    table.sort(slots)
    local changed = {}
    for _, slot in ipairs(slots) do
        if amount == 0 then
            break
        end
        local item = items[slot]
        local taken = math.min(amount, item.amount)
        amount = amount - taken
        item.amount = item.amount - taken
        if item.amount == 0 then
            items[slot] = nil
        end
        changed[slot] = true
    end
    return changed
end

local function moveBetween(items, from, to, amount)
    local item, target = items[from], items[to]
    if not item or from == to or to > cfg.inventory.slots then
        return nil, 'invalid slot'
    end
    amount = math.min(amount or item.amount, item.amount)

    if target and target.name == item.name and isSame(target.info, item.info) then
        amount = math.min(amount, getStackSize(item.name) - target.amount)
        if amount <= 0 then
            return nil, 'the stack is full'
        end
        target.amount = target.amount + amount
    elseif amount == item.amount then
        -- The whole stack: move it, or swap the two
        items[from], items[to] = target, item
        return { [from] = true, [to] = true }
    elseif target then
        return nil, 'the slot is taken'
    else
        items[to] = { name = item.name, amount = amount, info = deepCopy(item.info) }
    end

    item.amount = item.amount - amount
    if item.amount == 0 then
        items[from] = nil
    end
    return { [from] = true, [to] = true }
end

-- Saves right away, but never runs two saves for the same character at once. Changes made while
-- one is running are saved together afterwards, so many quick changes only take a few queries.
local function saveInventory(player)
    local characterId = player.characterId
    local save = pendingSaves[characterId]
    if save then
        save.items, save.dirty = player.inventory, true
        return
    end

    save = { items = player.inventory, dirty = true }
    pendingSaves[characterId] = save
    CreateThread(function()
        local failures = 0
        while save.dirty do
            save.dirty = false
            local ok, message = pcall(MySQL.update.await, SAVE_QUERY, {encodeInventory(save.items), characterId})
            if ok then
                failures = 0
                debugPrint('inventory', 'saved the inventory of %s', characterId)
            else
                failures = failures + 1
                print(('Could not save the inventory of character %s: %s'):format(characterId, message))
                if failures < 5 then
                    save.dirty = true
                    Wait(1000)
                end
            end
        end
        pendingSaves[characterId] = nil
    end)
end

-- Call before reading an inventory from the database, a player may have left with a save still running
function waitForInventorySave(characterId)
    while pendingSaves[characterId] do
        Wait(0)
    end
end

-- The live inventory of an online character, or one read from the database. nil if the character doesn't exist.
local function readInventory(characterId)
    local player = getOnlinePlayer(characterId)
    if player then
        return player.inventory
    end

    waitForInventorySave(characterId)
    local row = MySQL.single.await('SELECT inventory FROM playerdata WHERE character_id = ?', {characterId})
    return row and decodeInventory(row.inventory)
end

-- What the player's own window needs to know about some slots, empty ones only have a number
local function describeSlots(items, slots)
    local list = {}
    for slot in pairs(slots) do
        local item = items[slot]
        list[#list + 1] = {
            slot = slot,
            name = item and item.name,
            amount = item and item.amount,
            usable = item and isUsableItem(item.name)
        }
    end
    return list
end

-- Runs change(items) on the inventory and saves it. Returns true, or false and the reason.
local function changeInventory(characterId, change)
    local player = getOnlinePlayer(characterId)
    if player then
        local changed, reason = change(player.inventory)
        if not changed then
            return false, reason
        end
        saveInventory(player)
        if viewers[player.source] then
            TriggerClientEvent('nex_client:updateInventory', player.source, describeSlots(player.inventory, changed))
        end
        return true
    end

    -- One at a time, so two offline changes can't overwrite each other
    while offlineChanges[characterId] do
        Wait(0)
    end
    offlineChanges[characterId] = true
    local cameOnline = false
    local ok, result, reason = pcall(function()
        local items = readInventory(characterId)
        if not items then
            return false, 'character not found'
        end
        -- They may have joined while the database was working
        if getOnlinePlayer(characterId) then
            cameOnline = true
            return false
        end
        local changed, reason = change(items)
        if not changed then
            return false, reason
        end
        return updateOffline(SAVE_QUERY, {encodeInventory(items), characterId})
    end)
    offlineChanges[characterId] = nil

    if not ok then
        error(result, 0)
    end
    if cameOnline then
        return changeInventory(characterId, change)
    end
    return result, reason
end

-- The inventory of a new character, ready for the database
function createStartInventory()
    local items = {}
    for _, item in ipairs(cfg.startItems) do
        local added, reason = nil, 'not in cfg/items.lua'
        if cfg.items[item.name] then
            added, reason = addTo(items, item.name, item.amount or 1)
        end
        if not added then
            print(('Start item %s was skipped: %s'):format(item.name, reason))
        end
    end
    return encodeInventory(items)
end

-- These work online and offline

-- The items by slot, or false if the character doesn't exist
function getInventory(characterId)
    characterId = toCharacterId(characterId)
    local items = characterId and readInventory(characterId)
    debugPrint('inventory', 'getInventory %s: %s', characterId, items and 'found' or 'character not found')
    return items and deepCopy(items) or false
end

-- How many they have in total, or false if the character doesn't exist
function getItemCount(characterId, name)
    characterId = toCharacterId(characterId)
    local items = characterId and readInventory(characterId)
    local count = items and countItems(items, name) or false
    debugPrint('inventory', 'getItemCount %s %s: %s', characterId, name, count)
    return count
end

-- amount is 1 if you leave it out
function hasItem(characterId, name, amount)
    amount = toCount(amount or 1)
    local count = amount and getItemCount(characterId, name)
    return count and count >= amount or false
end

function canCarryItem(characterId, name, amount, info)
    characterId, amount = toCharacterId(characterId), toCount(amount or 1)
    local items = characterId and amount and cfg.items[name] and readInventory(characterId)
    local room = items and findRoom(items, name, amount, info and next(info) ~= nil and info or nil)
    debugPrint('inventory', 'canCarryItem %s %s x%s: %s', characterId, name, amount, room ~= nil and room ~= false)
    return room and true or false
end

local roomMessages = {
    ['too heavy'] = 'Du kan ikke bære mere',
    ['no free slots'] = 'Du har ikke plads til mere'
}

-- Returns false and gives nothing if they can't carry all of it.
-- An online player gets a notification either way, unless silent is true. The same for removeItem.
function addItem(characterId, name, amount, info, silent)
    characterId, amount = toCharacterId(characterId), toCount(amount or 1)
    if not characterId or not amount or not cfg.items[name] or (info ~= nil and type(info) ~= 'table') then
        debugPrint('inventory', 'addItem refused, invalid character id, amount, info or item %s', name)
        return false
    end
    -- An empty table is the same as no info
    if info and next(info) == nil then
        info = nil
    end

    local added, reason = changeInventory(characterId, function(items)
        return addTo(items, name, amount, info)
    end)
    debugPrint('inventory', 'addItem %s %s x%s: %s', characterId, name, amount, added and 'added' or reason)
    if not silent then
        if added then
            notifyChange(characterId, 'items', ('+%s %s'):format(amount, cfg.items[name].label), 'success', 'Inventar')
        elseif roomMessages[reason] then
            notifyChange(characterId, 'items', roomMessages[reason], 'error', 'Inventar')
        end
    end
    return added
end

-- Returns false and takes nothing if they don't have enough. slot is optional and only takes from that slot.
function removeItem(characterId, name, amount, slot, silent)
    characterId, amount = toCharacterId(characterId), toCount(amount or 1)
    if not characterId or not amount or (slot ~= nil and not toCount(slot)) then
        debugPrint('inventory', 'removeItem refused, invalid character id, amount or slot')
        return false
    end

    local removed, reason = changeInventory(characterId, function(items)
        return removeFrom(items, name, amount, slot)
    end)
    debugPrint('inventory', 'removeItem %s %s x%s: %s', characterId, name, amount, removed and 'removed' or reason)
    if removed and not silent then
        -- It may not be in cfg/items.lua anymore
        local item = cfg.items[name]
        notifyChange(characterId, 'items', ('-%s %s'):format(amount, item and item.label or name), 'info', 'Inventar')
    end
    return removed
end

-- Moves, stacks or swaps. Leave amount out to move everything in the slot.
-- Returns true, or false and the reason.
function moveItem(characterId, from, to, amount)
    characterId, from, to = toCharacterId(characterId), toCount(from), toCount(to)
    if not characterId or not from or not to or (amount ~= nil and not toCount(amount)) then
        debugPrint('inventory', 'moveItem refused, invalid character id, slot or amount')
        return false
    end

    local moved, reason = changeInventory(characterId, function(items)
        return moveBetween(items, from, to, amount and toCount(amount))
    end)
    debugPrint('inventory', 'moveItem %s slot %s to %s: %s', characterId, from, to, moved and 'moved' or reason)
    return moved, reason
end

RegisterNetEvent('nex_server:openInventory')
AddEventHandler('nex_server:openInventory', function()
    local player = getPlayerBySource(source)
    if not player then
        debugPrint('inventory', 'source %s could not open, playerdata not loaded', source)
        notify(source, 'Dine data er ikke klar endnu, prøv igen om lidt', 'warning', 'Inventar')
        return
    end
    viewers[source] = true
    TriggerClientEvent('nex_client:openInventory', source, describeSlots(player.inventory, player.inventory))
    debugPrint('inventory', 'source %s opened their inventory', source)
end)

RegisterNetEvent('nex_server:closeInventory')
AddEventHandler('nex_server:closeInventory', function()
    viewers[source] = nil
    debugPrint('inventory', 'source %s closed their inventory', source)
end)

local moveMessages = {
    ['the stack is full'] = 'Der er ikke plads til flere i stakken',
    ['the slot is taken'] = 'Pladsen er optaget'
}

RegisterNetEvent('nex_server:moveItem')
AddEventHandler('nex_server:moveItem', function(from, to, amount)
    local src = source
    local player = getPlayerBySource(src)
    if player then
        local moved, reason = moveItem(player.characterId, from, to, amount)
        if not moved and moveMessages[reason] then
            notify(src, moveMessages[reason], 'error', 'Inventar')
        end
    end
end)

AddEventHandler('playerDropped', function()
    viewers[source] = nil
end)

-- Changes that were waiting for another save when st-core stops
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then
        return
    end
    for characterId, save in pairs(pendingSaves) do
        if save.dirty then
            MySQL.update(SAVE_QUERY, {encodeInventory(save.items), characterId})
        end
    end
end)

-- giveitem <character id or server id> <item> [amount], for the server console and admins with
-- the ace permission command.giveitem
RegisterCommand('giveitem', function(src, args)
    local characterId = toCharacterId(args[1]) or getCharacterId(args[1])
    local added = characterId and addItem(characterId, args[2], tonumber(args[3] or 1) or 0)
    debugPrint('inventory', 'giveitem was used by source %s', src)
    replyToCommand(src, added and 'Item added' or 'Not added: unknown character or item, invalid amount, or no room', added)
end, true)

exports('getInventory', getInventory)
exports('getItemCount', getItemCount)
exports('hasItem', hasItem)
exports('canCarryItem', canCarryItem)
exports('addItem', addItem)
exports('removeItem', removeItem)
exports('moveItem', moveItem)
