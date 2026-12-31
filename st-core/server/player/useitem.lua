local usableItems = {} -- item name -> { callback, resource }

function isUsableItem(name)
    return usableItems[name] ~= nil
end

-- Runs callback(source, item) when a player uses the item. item has name, amount, slot and info.
-- The callback has to remove the item itself, if it should be used up.
function registerUsableItem(name, callback)
    if not cfg.items[name] then
        print(('Could not make %s usable, it is not in cfg/items.lua'):format(name))
        return false
    end
    usableItems[name] = { callback = callback, resource = GetInvokingResource() or GetCurrentResourceName() }
    debugPrint('inventory', '%s is now usable, registered by %s', name, usableItems[name].resource)
    return true
end

RegisterNetEvent('nex_server:useItem')
AddEventHandler('nex_server:useItem', function(slot)
    local src = source
    local player = getPlayerBySource(src)
    local item = player and player.inventory[slot]
    local usable = item and usableItems[item.name]
    if not usable then
        debugPrint('inventory', 'source %s could not use slot %s, it is empty or not usable', src, slot)
        return
    end

    debugPrint('inventory', 'source %s uses %s from slot %s', src, item.name, slot)
    usable.callback(src, { name = item.name, amount = item.amount, slot = slot, info = deepCopy(item.info) })
end)

-- The callback is gone when the resource that registered it stops
AddEventHandler('onResourceStop', function(resource)
    for name, usable in pairs(usableItems) do
        if usable.resource == resource then
            usableItems[name] = nil
        end
    end
end)

-- Items with heal in cfg/items.lua
for name, config in pairs(cfg.items) do
    if config.heal then
        registerUsableItem(name, function(src, item)
            if removeItem(getCharacterId(src), name, 1, item.slot, true) then
                TriggerClientEvent('nex_client:heal', src, config.heal)
                notify(src, ('Du brugte 1 %s'):format(config.label), 'success', 'Inventar')
            end
        end)
    end
end

exports('registerUsableItem', registerUsableItem)
