-- Every check is done here, because a player can change anything their client sends.
-- st-core knows which vehicles are out, so there is no status to save that can get out of sync.

local core = exports['st-core']

-- A bit more than on the client, because the server gets the position a little later
local MAX_DISTANCE = 10.0
local LEAVE_TIMEOUT = 5000

local busy = {} -- by source, so nobody can do two things at once

-- Shown in the chat if noxen_notify isn't running, or st-core has no notify yet
local function tell(src, message, kind)
    local ok, shown = pcall(function()
        return core:notify(src, message, kind, 'Garage')
    end)
    if not ok or not shown then
        TriggerClientEvent('chat:addMessage', src, { args = { 'Garage', message } })
    end
end

local function isNear(entity, position)
    return #(GetEntityCoords(entity) - position) < MAX_DISTANCE
end

local function isEmpty(netId)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    for seat = -1, 14 do
        if GetPedInVehicleSeat(vehicle, seat) ~= 0 then
            return false
        end
    end
    return true
end

local function getFreeSpot(garage)
    local vehicles = GetAllVehicles()
    for _, spot in ipairs(garage.spots) do
        if isSpotFree(spot, vehicles) then
            return { x = spot.x, y = spot.y, z = spot.z, h = spot.w }
        end
    end
end

-- Only what the window shows
local function toList(vehicles)
    local list = {}
    for i, vehicle in ipairs(vehicles) do
        list[i] = {
            vehicleId = vehicle.vehicleId,
            model = vehicle.model,
            label = vehicle.label,
            plate = vehicle.plate,
            fuel = vehicle.fuel,
            engine = vehicle.engineHealth / 10,
            body = vehicle.bodyHealth / 10,
            out = vehicle.netId ~= false
        }
    end
    return list
end

-- Registers an event from the client. action gets the source, the characterId, the garage and
-- whatever else the client sent. Only one runs at a time for each player.
local function onRequest(event, action)
    RegisterNetEvent(event, function(garageId, ...)
        local src = source
        local garage = cfg.garages[garageId]
        if busy[src] or not garage then
            debugPrint('garage', '%s from source %s ignored, busy or unknown garage', event, src)
            return
        end

        busy[src] = true
        local ok, message = pcall(function(...)
            local characterId = core:getCharacterId(src)
            if characterId then
                action(src, characterId, garage, ...)
            else
                tell(src, 'Dine data er ikke klar endnu, prøv igen om lidt', 'warning')
                TriggerClientEvent('st-garage:close', src)
            end
        end, ...)
        busy[src] = nil

        if not ok then
            print(('%s failed for source %s: %s'):format(event, src, message))
            tell(src, 'Der skete en fejl, prøv igen', 'error')
            TriggerClientEvent('st-garage:close', src)
        end
    end)
end

onRequest('st-garage:open', function(src, characterId, garage)
    if not isNear(GetPlayerPed(src), garage.garage) then
        debugPrint('garage', 'open refused, source %s is not at %s', src, garage.name)
        return
    end
    local vehicles = core:getVehicles(characterId)
    if #vehicles == 0 then
        tell(src, 'Du ejer ikke noget køretøj', 'error')
        return
    end
    TriggerClientEvent('st-garage:open', src, toList(vehicles))
    debugPrint('garage', 'character %s opened %s with %s vehicles', characterId, garage.name, #vehicles)
end)

-- Runs a button in the window. action gets the vehicle and all vehicles the character owns, and
-- returns a message if it didn't work.
local function onButton(event, action)
    onRequest(event, function(src, characterId, garage, vehicleId)
        local ped = GetPlayerPed(src)
        if not isNear(ped, garage.garage) or GetVehiclePedIsIn(ped, false) ~= 0 then
            debugPrint('garage', '%s refused, source %s is not on foot at %s', event, src, garage.name)
            TriggerClientEvent('st-garage:close', src)
            return
        end

        local vehicles = core:getVehicles(characterId)
        local vehicle
        for _, owned in ipairs(vehicles) do
            if owned.vehicleId == vehicleId then
                vehicle = owned
            end
        end

        local problem = 'Du ejer ikke dette køretøj'
        if vehicle then
            problem = action(src, garage, vehicle, vehicles)
        end
        debugPrint('garage', '%s character %s vehicle %s: %s', event, characterId, vehicleId, problem or 'done')
        if problem then
            tell(src, problem, 'error')
            -- What they saw may be old
            TriggerClientEvent('st-garage:update', src, toList(core:getVehicles(characterId)))
        end
    end)
end

onButton('st-garage:takeOut', function(src, garage, vehicle, vehicles)
    if vehicle.netId then
        return 'Dette køretøj er allerede ude'
    end

    local out = 0
    for _, owned in ipairs(vehicles) do
        out = out + (owned.netId and 1 or 0)
    end
    if out >= cfg.maxVehiclesOut then
        return cfg.maxVehiclesOut == 1 and 'Du kan kun have et køretøj ude'
            or ('Du kan kun have %s køretøjer ude'):format(cfg.maxVehiclesOut)
    end

    local spot = getFreeSpot(garage)
    if not spot then
        return 'Ingen pladser ledige'
    end
    local netId = core:spawnVehicle(vehicle.vehicleId, spot)
    if not netId then
        return 'Køretøjet kunne ikke hentes, kontakt en udvikler'
    end
    TriggerClientEvent('st-garage:enter', src, netId)
end)

onButton('st-garage:recall', function(src, _, vehicle)
    if not cfg.recall then
        return 'Køretøjet skal køres hertil'
    end
    if vehicle.netId then
        if not isEmpty(vehicle.netId) then
            return 'Der sidder nogen i køretøjet'
        end
        core:storeVehicle(vehicle.vehicleId)
    end
    tell(src, ('%s er tilbage i garagen'):format(vehicle.label), 'success')
    TriggerClientEvent('st-garage:update', src, toList(core:getVehicles(vehicle.characterId)))
end)

onRequest('st-garage:park', function(src, characterId, garage)
    local ped = GetPlayerPed(src)
    local entity = GetVehiclePedIsIn(ped, false)
    if entity == 0 or GetPedInVehicleSeat(entity, -1) ~= ped or not isNear(entity, garage.park) then
        debugPrint('garage', 'park refused, source %s is not driving at %s', src, garage.name)
        return
    end

    local vehicleId = core:getVehicleId(NetworkGetNetworkIdFromEntity(entity))
    local vehicle = vehicleId and core:getVehicle(vehicleId)
    if not vehicle or vehicle.characterId ~= characterId then
        tell(src, 'Du ejer ikke dette køretøj', 'error')
        return
    end

    -- Let them get out first, so they don't fall out of a vehicle that disappears
    TriggerClientEvent('st-garage:leave', src)
    local waited = 0
    while DoesEntityExist(entity) and GetPedInVehicleSeat(entity, -1) ~= 0 and waited < LEAVE_TIMEOUT do
        Wait(100)
        waited = waited + 100
    end
    -- Still there, or someone else took the seat
    if not DoesEntityExist(entity) or GetPedInVehicleSeat(entity, -1) ~= 0 or not core:storeVehicle(vehicleId) then
        debugPrint('garage', 'park of %s by character %s was interrupted', vehicleId, characterId)
        tell(src, 'Køretøjet blev ikke parkeret', 'error')
        return
    end
    tell(src, ('%s er parkeret'):format(vehicle.label), 'success')
    debugPrint('garage', 'character %s parked %s at %s', characterId, vehicleId, garage.name)
end)
