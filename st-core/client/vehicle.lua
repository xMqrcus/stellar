-- Puts mods and damage on vehicles the server has spawned, see server/vehicle/spawn.lua

local neonSides = { left = 0, right = 1, front = 2, back = 3 }

-- Some game functions return 1 instead of true
local function isOn(value)
    return value == true or value == 1
end

local function setMods(vehicle, mods)
    SetVehicleModKit(vehicle, 0)

    -- The wheels depend on the wheel type, so it has to be first
    SetVehicleWheelType(vehicle, mods.wheelType or 0)
    for name, id in pairs(vehicleParts) do
        SetVehicleMod(vehicle, id, mods[name] or -1, mods.customTyres or false)
    end
    ToggleVehicleMod(vehicle, 18, mods.turbo or false)
    ToggleVehicleMod(vehicle, 20, mods.tyreSmokeColour ~= nil)
    ToggleVehicleMod(vehicle, 22, mods.xenon or false)
    SetVehicleTyresCanBurst(vehicle, not mods.bulletproofTyres)
    SetVehicleWindowTint(vehicle, mods.windowTint or 0)
    SetVehicleNumberPlateTextIndex(vehicle, mods.plateStyle or 0)

    -- Newer vehicles have the livery as a part, older ones have it separately
    if GetNumVehicleMods(vehicle, 48) > 0 then
        SetVehicleMod(vehicle, 48, mods.livery or -1, false)
    elseif GetVehicleLiveryCount(vehicle) > 0 then
        SetVehicleLivery(vehicle, mods.livery or 0)
    end
    if GetVehicleRoofLiveryCount(vehicle) > 0 then
        SetVehicleRoofLivery(vehicle, mods.roofLivery or 0)
    end

    -- Without these the game picks random colours every time
    SetVehicleColours(vehicle, mods.primaryColour or 0, mods.secondaryColour or 0)
    SetVehicleExtraColours(vehicle, mods.pearlColour or 0, mods.wheelColour or 0)
    SetVehicleInteriorColour(vehicle, mods.interiorColour or 0)
    SetVehicleDashboardColour(vehicle, mods.dashboardColour or 0)
    ClearVehicleCustomPrimaryColour(vehicle)
    ClearVehicleCustomSecondaryColour(vehicle)
    if mods.customPrimary then
        SetVehicleCustomPrimaryColour(vehicle, mods.customPrimary.r, mods.customPrimary.g, mods.customPrimary.b)
    end
    if mods.customSecondary then
        SetVehicleCustomSecondaryColour(vehicle, mods.customSecondary.r, mods.customSecondary.g, mods.customSecondary.b)
    end

    SetVehicleXenonLightsColour(vehicle, mods.xenonColour or -1)
    if mods.tyreSmokeColour then
        SetVehicleTyreSmokeColor(vehicle, mods.tyreSmokeColour.r, mods.tyreSmokeColour.g, mods.tyreSmokeColour.b)
    end
    for side, id in pairs(neonSides) do
        SetVehicleNeonLightEnabled(vehicle, id, mods.neon ~= nil and mods.neon[side] or false)
    end
    if mods.neonColour then
        SetVehicleNeonLightsColour(vehicle, mods.neonColour.r, mods.neonColour.g, mods.neonColour.b)
    end

    for id, enabled in pairs(mods.extras or {}) do
        id = tonumber(id)
        if DoesExtraExist(vehicle, id) then
            SetVehicleExtra(vehicle, id, not enabled) -- the last value is disable
        end
    end
end

local function setCondition(vehicle, condition)
    for _, wheel in ipairs(condition.damage.tyres) do
        SetVehicleTyreBurst(vehicle, wheel, true, 1000.0)
    end
    for _, window in ipairs(condition.damage.windows) do
        SmashVehicleWindow(vehicle, window)
    end
    -- After the damage, because that also lowers the health
    SetVehicleBodyHealth(vehicle, condition.bodyHealth + 0.0)
    SetVehicleEngineHealth(vehicle, condition.engineHealth + 0.0)
    SetVehiclePetrolTankHealth(vehicle, condition.tankHealth + 0.0)
    SetVehicleDirtLevel(vehicle, condition.dirt + 0.0)
end

-- Every client near the vehicle gets this, but only the one that controls it can change it
AddStateBagChangeHandler('vehicleSetup', nil, function(bagName, _, setup)
    if not setup then
        return
    end

    CreateThread(function()
        -- The vehicle may not be created here yet
        local attempts = 0
        local vehicle = GetEntityFromStateBagName(bagName)
        while vehicle == 0 do
            attempts = attempts + 1
            if attempts > 100 then
                return
            end
            Wait(100)
            vehicle = GetEntityFromStateBagName(bagName)
        end

        -- Control can move to another player, so wait until someone has done it
        while true do
            Wait(100)
            local current = DoesEntityExist(vehicle) and Entity(vehicle).state.vehicleSetup
            if not current or current.version ~= setup.version then
                return
            end
            if NetworkGetEntityOwner(vehicle) == PlayerId() then
                break
            end
        end

        SetVehicleNumberPlateText(vehicle, setup.plate)
        SetVehicleFuelLevel(vehicle, setup.fuel + 0.0)
        setMods(vehicle, setup.mods)
        if setup.condition then
            setCondition(vehicle, setup.condition)
        end
        -- Give the game time to send the damage to the server, which reads it from now on
        Wait(1000)
        TriggerServerEvent('nex_server:vehicleReady', NetworkGetNetworkIdFromEntity(vehicle), setup.version)
        debugPrint('vehicle', 'set up vehicle with plate %s', setup.plate)
    end)
end)

local function toColour(r, g, b)
    return { r = r, g = g, b = b }
end

-- All mods on a vehicle, in the format setVehicleMods takes. Made for a tuning shop: show the
-- changes on the client, then send this to your server script, check it there and save it.
-- Standard parts are false, so they also replace what was saved before.
function GetVehicleMods(vehicle)
    local function atLeastZero(value)
        return value >= 0 and value or false
    end

    local mods = {
        wheelType = atLeastZero(GetVehicleWheelType(vehicle)),
        customTyres = isOn(GetVehicleModVariation(vehicle, 23)),
        turbo = isOn(IsToggleModOn(vehicle, 18)),
        xenon = isOn(IsToggleModOn(vehicle, 22)),
        bulletproofTyres = not isOn(GetVehicleTyresCanBurst(vehicle)),
        windowTint = atLeastZero(GetVehicleWindowTint(vehicle)),
        plateStyle = atLeastZero(GetVehicleNumberPlateTextIndex(vehicle)),
        interiorColour = GetVehicleInteriorColour(vehicle),
        dashboardColour = GetVehicleDashboardColour(vehicle),
        customPrimary = isOn(GetIsVehiclePrimaryColourCustom(vehicle)) and toColour(GetVehicleCustomPrimaryColour(vehicle)),
        customSecondary = isOn(GetIsVehicleSecondaryColourCustom(vehicle)) and toColour(GetVehicleCustomSecondaryColour(vehicle)),
        tyreSmokeColour = isOn(IsToggleModOn(vehicle, 20)) and toColour(GetVehicleTyreSmokeColor(vehicle)),
        neonColour = toColour(GetVehicleNeonLightsColour(vehicle)),
        neon = {},
        extras = {}
    }
    for name, id in pairs(vehicleParts) do
        mods[name] = atLeastZero(GetVehicleMod(vehicle, id))
    end
    mods.primaryColour, mods.secondaryColour = GetVehicleColours(vehicle)
    mods.pearlColour, mods.wheelColour = GetVehicleExtraColours(vehicle)
    -- 255 is the standard colour
    local xenonColour = GetVehicleXenonLightsColour(vehicle)
    mods.xenonColour = xenonColour >= 0 and xenonColour <= 12 and xenonColour

    if GetNumVehicleMods(vehicle, 48) > 0 then
        mods.livery = atLeastZero(GetVehicleMod(vehicle, 48))
    else
        mods.livery = atLeastZero(GetVehicleLivery(vehicle))
    end
    mods.roofLivery = atLeastZero(GetVehicleRoofLivery(vehicle))

    for side, id in pairs(neonSides) do
        mods.neon[side] = isOn(IsVehicleNeonLightEnabled(vehicle, id))
    end
    for id = 0, 20 do
        if DoesExtraExist(vehicle, id) then
            mods.extras[tostring(id)] = isOn(IsVehicleExtraTurnedOn(vehicle, id))
        end
    end
    return mods
end

exports('getVehicleMods', GetVehicleMods)
