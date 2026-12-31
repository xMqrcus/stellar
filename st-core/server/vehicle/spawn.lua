-- Vehicles in the world. The server creates them, and a client puts on the mods and the damage,
-- because only clients can do that. The server reads the condition itself, so clients can't fake it.

local SAVE_INTERVAL = 10 * 1000
local CONDITION_QUERY = 'UPDATE vehicles SET engine_health = ?, body_health = ?, tank_health = ?, dirt = ?, damage = ?, location = ? WHERE vehicle_id = ?'
local WHEELS = { 0, 1, 2, 3, 4, 5, 45, 47 }

local vehicleIdByEntity = {}
local setupVersion = 0

-- One decimal. Below 0 the engine burns, so a wreck comes back broken but not on fire.
local function toHealth(value)
    return math.max(0.0, math.min(1000.0, math.floor(value * 10 + 0.5) / 10))
end

-- Reads the condition from the world into the live data
function updateCondition(spawned)
    local entity, data = spawned.entity, spawned.data
    -- Until a client has put the damage on, the vehicle in the world is brand new
    if not spawned.ready or not DoesEntityExist(entity) then
        return
    end

    data.engineHealth = toHealth(GetVehicleEngineHealth(entity))
    data.bodyHealth = toHealth(GetVehicleBodyHealth(entity))
    data.tankHealth = toHealth(GetVehiclePetrolTankHealth(entity))
    data.dirt = math.floor(GetVehicleDirtLevel(entity) * 10 + 0.5) / 10

    local tyres, windows = {}, {}
    for _, wheel in ipairs(WHEELS) do
        if IsVehicleTyreBurst(entity, wheel, false) then
            tyres[#tyres + 1] = wheel
        end
    end
    for window = 0, 7 do
        if not IsVehicleWindowIntact(entity, window) then
            windows[#windows + 1] = window
        end
    end
    data.damage = { tyres = tyres, windows = windows }

    local coords = GetEntityCoords(entity)
    data.location = toLocation({ x = coords.x, y = coords.y, z = coords.z, h = GetEntityHeading(entity) }) or data.location
end

-- The parameters for CONDITION_QUERY, or nil if nothing changed since the last save
local function getConditionChange(spawned)
    updateCondition(spawned)
    local data = spawned.data
    local location = data.location
    local condition = table.concat({
        data.engineHealth, data.bodyHealth, data.tankHealth, data.dirt,
        table.concat(data.damage.tyres, ','), table.concat(data.damage.windows, ','),
        location.x, location.y, location.z, location.h
    }, ' ')
    if not spawned.ready or condition == spawned.savedCondition then
        return nil
    end
    spawned.savedCondition = condition
    return {data.engineHealth, data.bodyHealth, data.tankHealth, data.dirt, json.encode(data.damage),
        json.encode(data.location), data.vehicleId}
end

local function saveCondition(spawned)
    local parameters = getConditionChange(spawned)
    if parameters then
        MySQL.update.await(CONDITION_QUERY, parameters)
        debugPrint('vehicle', 'saved the condition of %s', spawned.data.vehicleId)
    end
end

-- Tells the client that controls the vehicle how it should look. It stays on the vehicle until
-- one has done it, so it also works if nobody is near yet.
function sendVehicleSetup(vehicleId)
    local spawned = spawnedVehicles[vehicleId]
    if not spawned or not DoesEntityExist(spawned.entity) then
        return
    end

    local data = spawned.data
    setupVersion = setupVersion + 1
    spawned.setupVersion = setupVersion
    Entity(spawned.entity).state:set('vehicleSetup', {
        version = setupVersion,
        plate = data.plate,
        fuel = data.fuel,
        mods = data.mods,
        -- Only the first time, or a changed colour would also undo new damage
        condition = not spawned.ready and {
            engineHealth = data.engineHealth,
            bodyHealth = data.bodyHealth,
            tankHealth = data.tankHealth,
            dirt = data.dirt,
            damage = data.damage
        } or nil
    }, true)
end

RegisterNetEvent('nex_server:vehicleReady')
AddEventHandler('nex_server:vehicleReady', function(netId, version)
    local entity = type(netId) == 'number' and NetworkGetEntityFromNetworkId(netId) or 0
    local spawned = spawnedVehicles[vehicleIdByEntity[entity]]
    if not spawned or spawned.setupVersion ~= version or NetworkGetEntityOwner(entity) ~= source then
        debugPrint('vehicle', 'vehicleReady from source %s ignored', source)
        return
    end
    spawned.ready = true
    Entity(entity).state:set('vehicleSetup', nil, true)
    debugPrint('vehicle', 'source %s has set up %s', source, spawned.data.vehicleId)
end)

local function forget(vehicleId)
    vehicleIdByEntity[spawnedVehicles[vehicleId].entity] = nil
    spawnedVehicles[vehicleId] = nil
end

-- Call inside withVehicle. Returns false if it isn't out.
function removeFromWorld(vehicleId)
    local spawned = spawnedVehicles[vehicleId]
    if not spawned then
        return false
    end
    saveCondition(spawned)
    -- It may have been removed by something else while the database was working
    if spawnedVehicles[vehicleId] then
        forget(vehicleId)
        if DoesEntityExist(spawned.entity) then
            DeleteEntity(spawned.entity)
        end
    end
    return true
end

-- Puts the vehicle in the world. location is { x, y, z, h }, or where it was last if you leave it out.
-- Returns the network id, or false.
function spawnVehicle(vehicleId, location)
    vehicleId = toVehicleId(vehicleId)
    if not vehicleId then
        debugPrint('vehicle', 'spawnVehicle refused, invalid vehicle id')
        return false
    end
    return withVehicle(vehicleId, function()
        if spawnedVehicles[vehicleId] then
            debugPrint('vehicle', 'spawnVehicle refused, %s is already out', vehicleId)
            return false
        end

        local data = readVehicle(vehicleId)
        local config = data and cfg.vehicles[data.model]
        local place = data and toLocation(location or data.location)
        if not config or not place then
            debugPrint('vehicle', 'spawnVehicle %s refused, vehicle, model or location not found', vehicleId)
            return false
        end

        local entity = CreateVehicleServerSetter(GetHashKey(data.model), config.type, place.x, place.y, place.z, place.h)
        if not entity or entity == 0 or not DoesEntityExist(entity) then
            print(('Could not spawn vehicle %s (%s). Is OneSync on?'):format(vehicleId, data.model))
            return false
        end
        SetEntityOrphanMode(entity, 2) -- the server keeps it when nobody is near

        data.netId = NetworkGetNetworkIdFromEntity(entity)
        data.location = place
        spawnedVehicles[vehicleId] = { entity = entity, data = data, ready = false }
        vehicleIdByEntity[entity] = vehicleId
        sendVehicleSetup(vehicleId)
        debugPrint('vehicle', 'spawned %s with network id %s', vehicleId, data.netId)
        return data.netId
    end)
end

-- Saves the vehicle and removes it from the world. Returns false if it isn't out.
function storeVehicle(vehicleId)
    vehicleId = toVehicleId(vehicleId)
    local stored = vehicleId and withVehicle(vehicleId, function()
        return removeFromWorld(vehicleId)
    end) or false
    debugPrint('vehicle', 'storeVehicle %s: %s', vehicleId, stored and 'stored' or 'not out')
    return stored
end

-- The vehicleId of a vehicle in the world, from its network id. false if it isn't a saved vehicle.
function getVehicleId(netId)
    local entity = type(netId) == 'number' and NetworkGetEntityFromNetworkId(netId) or 0
    local vehicleId = vehicleIdByEntity[entity] or false
    debugPrint('vehicle', 'getVehicleId %s: %s', netId, vehicleId)
    return vehicleId
end

CreateThread(function()
    while true do
        Wait(SAVE_INTERVAL)
        local vehicleIds = {}
        for vehicleId in pairs(spawnedVehicles) do
            vehicleIds[#vehicleIds + 1] = vehicleId
        end
        for _, vehicleId in ipairs(vehicleIds) do
            local ok, message = pcall(withVehicle, vehicleId, function()
                if spawnedVehicles[vehicleId] then
                    saveCondition(spawnedVehicles[vehicleId])
                end
            end)
            if not ok then
                print(('Could not save vehicle %s: %s'):format(vehicleId, message))
                if spawnedVehicles[vehicleId] then
                    spawnedVehicles[vehicleId].savedCondition = nil
                end
            end
        end
    end
end)

-- Something else deleted it. The player still owns it and can take it out again.
AddEventHandler('entityRemoved', function(entity)
    local vehicleId = vehicleIdByEntity[entity]
    if vehicleId then
        local parameters = getConditionChange(spawnedVehicles[vehicleId])
        forget(vehicleId)
        if parameters then
            MySQL.update(CONDITION_QUERY, parameters)
        end
        debugPrint('vehicle', '%s was removed from the world', vehicleId)
    end
end)

-- Nothing would save them anymore after st-core stops
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then
        return
    end
    for _, spawned in pairs(spawnedVehicles) do
        local parameters = getConditionChange(spawned)
        if parameters then
            MySQL.update(CONDITION_QUERY, parameters)
        end
        if DoesEntityExist(spawned.entity) then
            DeleteEntity(spawned.entity)
        end
    end
end)

exports('spawnVehicle', spawnVehicle)
exports('storeVehicle', storeVehicle)
exports('getVehicleId', getVehicleId)
