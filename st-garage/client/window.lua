-- The window is client/ui. Nothing runs here while it is closed.

local openGarage = false -- the garage it was opened at
local isOpen = false

function isWindowOpen()
    return isOpen
end

function requestWindow(garageId)
    openGarage = garageId
    debugPrint('garage', 'asking the server for the vehicles')
    TriggerServerEvent('st-garage:open', garageId)
end

function closeWindow()
    if isOpen then
        isOpen = false
        SetNuiFocus(false, false)
        SendNUIMessage({ action = 'close' })
        debugPrint('garage', 'closed')
    end
end

-- Only clients know the top speed
local function addTopSpeed(vehicles)
    for _, vehicle in ipairs(vehicles) do
        local model = GetHashKey(vehicle.model)
        vehicle.topSpeed = IsModelInCdimage(model) and math.floor(GetVehicleModelEstimatedMaxSpeed(model) * 3.6 + 0.5) or 0
    end
    return vehicles
end

RegisterNetEvent('st-garage:open', function(vehicles)
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'open',
        name = cfg.garages[openGarage].name,
        recall = cfg.recall,
        vehicles = addTopSpeed(vehicles)
    })
    debugPrint('garage', 'opened with %s vehicles', #vehicles)
end)

-- Ignored if they closed it while waiting
RegisterNetEvent('st-garage:update', function(vehicles)
    if isOpen then
        SendNUIMessage({ action = 'update', vehicles = addTopSpeed(vehicles) })
        debugPrint('garage', 'updated')
    end
end)

RegisterNetEvent('st-garage:close', closeWindow)

-- Sent by the window

RegisterNUICallback('close', function(_, cb)
    closeWindow()
    cb({})
end)

RegisterNUICallback('takeOut', function(data, cb)
    TriggerServerEvent('st-garage:takeOut', openGarage, data.vehicleId)
    cb({})
end)

RegisterNUICallback('recall', function(data, cb)
    TriggerServerEvent('st-garage:recall', openGarage, data.vehicleId)
    cb({})
end)
