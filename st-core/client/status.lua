-- Health, armour and location. Saved together with the clothing, see client/clothing.lua.

-- A player who died gets full health when they respawn, not the health that was saved before
local diedSinceSpawn = false

AddEventHandler('gameEventTriggered', function(name, args)
    if name == 'CEventNetworkEntityDamage' and args[1] == PlayerPedId() and IsEntityDead(args[1]) then
        diedSinceSpawn = true
        debugPrint('status', 'died, the saved health is not used for the next spawn')
    end
end)

function SavePlayerStatus()
    local ped = PlayerPedId()
    if IsEntityDead(ped) then
        debugPrint('status', 'not saved, dead')
        return
    end

    local coords = GetEntityCoords(ped)
    TriggerServerEvent('nex_server:savePlayerStatus', {
        health = GetEntityHealth(ped),
        armour = GetPedArmour(ped),
        location = { x = coords.x, y = coords.y, z = coords.z, h = GetEntityHeading(ped) }
    })
end

-- Call after the model is set, because that creates a new ped
function LoadPlayerStatus(status)
    local ped = PlayerPedId()
    local location = status.location
    if location then
        SetEntityCoords(ped, location.x, location.y, location.z)
        SetEntityHeading(ped, location.h)

        if not diedSinceSpawn then
            -- 100 and below is dead
            SetEntityHealth(ped, math.max(101, math.min(status.health, GetEntityMaxHealth(ped))))
            SetPedArmour(ped, status.armour)
        end
    end
    debugPrint('status', 'loaded, location: %s, health and armour: %s', location and 'saved' or 'none', location and not diedSinceSpawn and 'saved' or 'full')
    diedSinceSpawn = false
end
