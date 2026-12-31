-- The data of every vehicle. Each has a permanent vehicleId and belongs to a characterId.
-- Vehicles that are out in the world are in spawnedVehicles, everything else is read from the database.

local COLUMNS = 'vehicle_id, character_id, model, plate, engine_health, body_health, tank_health, fuel, dirt, mods, damage, location'

-- Vehicles in the world, by vehicle id. Handled by server/vehicle/spawn.lua.
spawnedVehicles = {}

local locks = {}

-- Runs action() while nothing else changes the vehicle, so two changes can't overwrite each other.
-- Don't call it for the same vehicle inside action.
function withVehicle(vehicleId, action)
    while locks[vehicleId] do
        Wait(0)
    end
    locks[vehicleId] = true
    local result = table.pack(pcall(action))
    locks[vehicleId] = nil
    if not result[1] then
        error(result[2], 0)
    end
    return table.unpack(result, 2, result.n)
end

local function decodeRow(row)
    -- Vehicles that were removed from cfg/vehicles.lua keep their data, but can't be spawned
    local config = cfg.vehicles[row.model]
    return {
        vehicleId = row.vehicle_id,
        characterId = row.character_id,
        model = row.model,
        label = config and config.label or row.model,
        plate = row.plate,
        engineHealth = row.engine_health,
        bodyHealth = row.body_health,
        tankHealth = row.tank_health,
        fuel = row.fuel,
        dirt = row.dirt,
        mods = row.mods and json.decode(row.mods) or {},
        damage = row.damage and json.decode(row.damage) or { tyres = {}, windows = {} },
        location = row.location and json.decode(row.location) or false,
        netId = false -- the network id while it is out in the world
    }
end

-- The live data if it is out, or a copy from the database. nil if it doesn't exist.
function readVehicle(vehicleId)
    local spawned = spawnedVehicles[vehicleId]
    if spawned then
        updateCondition(spawned)
        return spawned.data
    end
    local row = MySQL.single.await(('SELECT %s FROM vehicles WHERE vehicle_id = ?'):format(COLUMNS), {vehicleId})
    return row and decodeRow(row)
end

-- Two letters and five digits
local function generatePlate()
    local plate
    repeat
        plate = ('%s%s%05d'):format(string.char(math.random(65, 90)), string.char(math.random(65, 90)), math.random(0, 99999))
    until not MySQL.scalar.await('SELECT 1 FROM vehicles WHERE plate = ?', {plate})
    return plate
end

-- Gives a character a new vehicle. mods is optional. Returns the vehicleId, or false.
-- An online owner gets a notification, unless silent is true. The same for setVehicleOwner.
function createVehicle(characterId, model, mods, silent)
    characterId = toCharacterId(characterId)
    model = type(model) == 'string' and model:lower()
    local clean, invalid = mergeMods({}, mods or {})
    if not model or not cfg.vehicles[model] or not clean then
        debugPrint('vehicle', 'createVehicle refused, model %s is not in cfg/vehicles.lua or invalid mod: %s', model, invalid)
        return false
    end
    if not characterId or not getPlayerData(characterId) then
        debugPrint('vehicle', 'createVehicle refused, character %s not found', characterId)
        return false
    end

    local vehicleId = generateVehicleId()
    MySQL.query.await('INSERT INTO vehicles(vehicle_id, character_id, model, plate, mods) VALUES(?, ?, ?, ?, ?)',
        {vehicleId, characterId, model, generatePlate(), json.encode(clean)})
    debugPrint('vehicle', 'created %s, a %s for character %s', vehicleId, model, characterId)
    if not silent then
        notifyChange(characterId, 'vehicles', ('Du har fået: %s'):format(cfg.vehicles[model].label), 'success', 'Køretøj')
    end
    return vehicleId
end

-- Everything about a vehicle, or false if it doesn't exist
function getVehicle(vehicleId)
    vehicleId = toVehicleId(vehicleId)
    local data = vehicleId and readVehicle(vehicleId)
    debugPrint('vehicle', 'getVehicle %s: %s', vehicleId, data and 'found' or 'not found')
    return data and deepCopy(data) or false
end

-- A list with everything about each vehicle a character owns
function getVehicles(characterId)
    characterId = toCharacterId(characterId)
    if not characterId then
        return {}
    end

    local result = {}
    for _, row in ipairs(MySQL.query.await(('SELECT %s FROM vehicles WHERE character_id = ? ORDER BY model, vehicle_id'):format(COLUMNS), {characterId})) do
        local spawned = spawnedVehicles[row.vehicle_id]
        if spawned then
            updateCondition(spawned)
        end
        result[#result + 1] = spawned and deepCopy(spawned.data) or decodeRow(row)
    end
    debugPrint('vehicle', 'getVehicles %s: %s', characterId, #result)
    return result
end

-- Returns true, or false if the vehicle or the character doesn't exist
function setVehicleOwner(vehicleId, characterId, silent)
    vehicleId, characterId = toVehicleId(vehicleId), toCharacterId(characterId)
    if not vehicleId or not characterId or not getPlayerData(characterId) then
        debugPrint('vehicle', 'setVehicleOwner refused, invalid vehicle or character')
        return false
    end
    return withVehicle(vehicleId, function()
        local data = readVehicle(vehicleId)
        if not data then
            debugPrint('vehicle', 'setVehicleOwner refused, %s not found', vehicleId)
            return false
        end
        MySQL.update.await('UPDATE vehicles SET character_id = ? WHERE vehicle_id = ?', {characterId, vehicleId})
        local oldOwner = data.characterId
        data.characterId = characterId
        debugPrint('vehicle', '%s now belongs to %s', vehicleId, characterId)
        if oldOwner ~= characterId and not silent then
            notifyChange(oldOwner, 'vehicles', ('Du ejer ikke længere: %s'):format(data.label), 'info', 'Køretøj')
            notifyChange(characterId, 'vehicles', ('Du har fået: %s'):format(data.label), 'success', 'Køretøj')
        end
        return true
    end)
end

-- Changes only the mods you pass, false removes one. Returns false and changes nothing if one is invalid.
function setVehicleMods(vehicleId, changes)
    vehicleId = toVehicleId(vehicleId)
    if not vehicleId then
        debugPrint('vehicle', 'setVehicleMods refused, invalid vehicle id')
        return false
    end
    return withVehicle(vehicleId, function()
        local data = readVehicle(vehicleId)
        if not data then
            debugPrint('vehicle', 'setVehicleMods refused, %s not found', vehicleId)
            return false
        end
        local mods, invalid = mergeMods(data.mods, changes)
        if not mods then
            debugPrint('vehicle', 'setVehicleMods %s refused, invalid: %s', vehicleId, invalid)
            return false
        end
        MySQL.update.await('UPDATE vehicles SET mods = ? WHERE vehicle_id = ?', {json.encode(mods), vehicleId})
        data.mods = mods
        sendVehicleSetup(vehicleId)
        debugPrint('vehicle', 'saved mods for %s', vehicleId)
        return true
    end)
end

-- fuel is from 0 to 100
function setVehicleFuel(vehicleId, fuel)
    vehicleId = toVehicleId(vehicleId)
    if not vehicleId or type(fuel) ~= 'number' or not (fuel >= 0 and fuel <= 100) then
        debugPrint('vehicle', 'setVehicleFuel refused, invalid vehicle id or amount')
        return false
    end
    return withVehicle(vehicleId, function()
        local data = readVehicle(vehicleId)
        if not data then
            debugPrint('vehicle', 'setVehicleFuel refused, %s not found', vehicleId)
            return false
        end
        MySQL.update.await('UPDATE vehicles SET fuel = ? WHERE vehicle_id = ?', {fuel, vehicleId})
        data.fuel = fuel
        sendVehicleSetup(vehicleId)
        debugPrint('vehicle', '%s now has %s fuel', vehicleId, fuel)
        return true
    end)
end

-- Removes the vehicle for good, also from the world
function deleteVehicle(vehicleId)
    vehicleId = toVehicleId(vehicleId)
    if not vehicleId then
        debugPrint('vehicle', 'deleteVehicle refused, invalid vehicle id')
        return false
    end
    return withVehicle(vehicleId, function()
        removeFromWorld(vehicleId)
        local deleted = MySQL.update.await('DELETE FROM vehicles WHERE vehicle_id = ?', {vehicleId}) > 0
        debugPrint('vehicle', 'deleteVehicle %s: %s', vehicleId, deleted and 'deleted' or 'not found')
        return deleted
    end)
end

exports('createVehicle', createVehicle)
exports('getVehicle', getVehicle)
exports('getVehicles', getVehicles)
exports('setVehicleOwner', setVehicleOwner)
exports('setVehicleMods', setVehicleMods)
exports('setVehicleFuel', setVehicleFuel)
exports('deleteVehicle', deleteVehicle)
