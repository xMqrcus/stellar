-- The window is client/ui. Nothing runs here while the inventory is closed.
local isOpen = false

-- Registered as a key binding, so players can change the key in the FiveM settings
RegisterCommand('inventory', function()
    if isOpen or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then
        return
    end
    debugPrint('inventory', 'asking the server for the inventory')
    TriggerServerEvent('nex_server:openInventory')
end, false)
RegisterKeyMapping('inventory', 'Åbn inventar', 'keyboard', cfg.inventory.key)

RegisterNetEvent('nex_client:openInventory')
AddEventHandler('nex_client:openInventory', function(slots)
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', slots = slots })
    debugPrint('inventory', 'opened with %s items', #slots)
end)

RegisterNetEvent('nex_client:updateInventory')
AddEventHandler('nex_client:updateInventory', function(slots)
    SendNUIMessage({ action = 'update', slots = slots })
    debugPrint('inventory', '%s slots changed', #slots)
end)

RegisterNetEvent('nex_client:heal')
AddEventHandler('nex_client:heal', function(amount)
    local ped = PlayerPedId()
    -- Dead players have to be revived some other way
    if not IsEntityDead(ped) then
        SetEntityHealth(ped, math.min(GetEntityHealth(ped) + amount, GetEntityMaxHealth(ped)))
        debugPrint('inventory', 'healed %s', amount)
    end
end)

-- Sent by the window

RegisterNUICallback('ready', function(_, cb)
    cb({ items = cfg.items, slots = cfg.inventory.slots, maxWeight = cfg.inventory.maxWeight, key = cfg.inventory.key })
end)

RegisterNUICallback('close', function(_, cb)
    isOpen = false
    SetNuiFocus(false, false)
    TriggerServerEvent('nex_server:closeInventory')
    debugPrint('inventory', 'closed')
    cb({})
end)

RegisterNUICallback('move', function(data, cb)
    TriggerServerEvent('nex_server:moveItem', data.from, data.to, data.amount)
    cb({})
end)

RegisterNUICallback('use', function(data, cb)
    TriggerServerEvent('nex_server:useItem', data.slot)
    cb({})
end)
