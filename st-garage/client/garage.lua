-- The blips, the markers and the E key. Runs every frame only when there is something to draw.

local NEAR_DISTANCE = 60.0
local GARAGE_MARKER_DISTANCE, PARK_MARKER_DISTANCE = 10.0, 55.0
local GARAGE_DISTANCE, PARK_DISTANCE = 1.7, 3.0
local KEY_E = 38

local nearby = {} -- the garages close to the player: { id, garage, freeSpots }

local function showHelp(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, true, -1)
end

local function drawVehicleMarker(position, size, r, g, b)
    DrawMarker(36, position.x, position.y, position.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
        size, size, size, r, g, b, 200, false, true, 2, false, nil, nil, false)
end

-- Returns true if it drew something
local function handleGarage(id, garage, freeSpots, coords)
    local distance = #(coords - garage.garage)
    if distance >= GARAGE_MARKER_DISTANCE then
        return false
    end
    drawVehicleMarker(garage.garage, 1.5, 0, 128, 255)

    if distance < GARAGE_DISTANCE and not isWindowOpen() then
        showHelp('Tryk ~INPUT_PICKUP~ for at åbne garagen')
        for i, spot in ipairs(garage.spots) do
            if freeSpots[i] then
                drawVehicleMarker(spot, 0.7, 0, 128, 255)
            else
                drawVehicleMarker(spot, 0.7, 185, 70, 70)
            end
        end
        if IsControlJustPressed(0, KEY_E) then
            requestWindow(id)
        end
    end
    return true
end

local function handleParking(id, garage, coords)
    local distance = #(coords - garage.park)
    if distance >= PARK_MARKER_DISTANCE then
        return false
    end
    DrawMarker(1, garage.park.x, garage.park.y, garage.park.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
        3.0, 3.0, 1.0, 255, 255, 255, 200, false, false, 2, false, nil, nil, false)

    if distance < PARK_DISTANCE then
        showHelp('Tryk ~INPUT_PICKUP~ for at parkere køretøjet')
        if IsControlJustPressed(0, KEY_E) then
            debugPrint('garage', 'asking to park at %s', garage.name)
            TriggerServerEvent('st-garage:park', id)
        end
    end
    return true
end

CreateThread(function()
    for _, garage in ipairs(cfg.garages) do
        local blip = AddBlipForCoord(garage.garage.x, garage.garage.y, garage.garage.z)
        SetBlipSprite(blip, cfg.blip.sprite)
        SetBlipDisplay(blip, 2)
        SetBlipScale(blip, cfg.blip.scale)
        SetBlipColour(blip, cfg.blip.colour)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(cfg.blip.name)
        EndTextCommandSetBlipName(blip)
    end
end)

-- Finds the garages close by, and keeps the game's own parked cars off the spots
CreateThread(function()
    while true do
        local coords = GetEntityCoords(PlayerPedId())
        local found = {}
        for id, garage in ipairs(cfg.garages) do
            if #(coords - garage.garage) < NEAR_DISTANCE or #(coords - garage.park) < NEAR_DISTANCE then
                local vehicles, freeSpots = GetGamePool('CVehicle'), {}
                for i, spot in ipairs(garage.spots) do
                    freeSpots[i] = isSpotFree(spot, vehicles)
                    RemoveVehiclesFromGeneratorsInArea(spot.x - 2.0, spot.y - 2.0, spot.z - 2.0,
                        spot.x + 2.0, spot.y + 2.0, spot.z + 2.0)
                end
                found[#found + 1] = { id = id, garage = garage, freeSpots = freeSpots }
            end
        end
        nearby = found
        Wait(1000)
    end
end)

CreateThread(function()
    while true do
        local drawn = false
        if #nearby > 0 then
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            local vehicle = GetVehiclePedIsIn(ped, false)
            for _, near in ipairs(nearby) do
                if vehicle == 0 then
                    drawn = not IsEntityDead(ped) and handleGarage(near.id, near.garage, near.freeSpots, coords) or drawn
                elseif GetPedInVehicleSeat(vehicle, -1) == ped then
                    drawn = handleParking(near.id, near.garage, coords) or drawn
                end
            end
        end
        Wait(drawn and 0 or 500)
    end
end)

RegisterNetEvent('st-garage:leave', function()
    local ped = PlayerPedId()
    TaskLeaveVehicle(ped, GetVehiclePedIsIn(ped, false), 0)
end)

-- The server has put the vehicle on a spot, so get in it
RegisterNetEvent('st-garage:enter', function(netId)
    closeWindow()
    local deadline = GetGameTimer() + 5000
    while not NetworkDoesNetworkIdExist(netId) or not DoesEntityExist(NetworkGetEntityFromNetworkId(netId)) do
        if GetGameTimer() > deadline then
            debugPrint('garage', 'vehicle %s did not show up here', netId)
            return
        end
        Wait(50)
    end
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    SetVehicleOnGroundProperly(vehicle)
    SetPedIntoVehicle(PlayerPedId(), vehicle, -1)
    debugPrint('garage', 'got into vehicle %s', netId)
end)
