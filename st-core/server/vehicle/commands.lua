-- For the server console and admins with the ace permission command.<name>

local function reply(src, message)
    if src == 0 then
        print(message)
    else
        TriggerClientEvent('chat:addMessage', src, { args = { message } })
    end
end

-- givevehicle <character id or server id> <model>
RegisterCommand('givevehicle', function(src, args)
    local characterId = toCharacterId(args[1]) or getCharacterId(args[1])
    local vehicleId = characterId and createVehicle(characterId, args[2])
    debugPrint('vehicle', 'givevehicle was used by source %s', src)
    reply(src, vehicleId and ('Vehicle created: %s'):format(vehicleId) or 'Not created: unknown character or model')
end, true)

-- spawnvehicle <vehicle id> [server id], in front of that player, or yourself if you leave it out
RegisterCommand('spawnvehicle', function(src, args)
    local target = tonumber(args[2]) or src
    local ped = target ~= 0 and GetPlayerPed(target) or 0
    debugPrint('vehicle', 'spawnvehicle was used by source %s', src)
    if ped == 0 then
        reply(src, 'Not spawned: write the server id of a player who is online')
        return
    end

    local coords, heading = GetEntityCoords(ped), GetEntityHeading(ped)
    local angle = math.rad(heading)
    local netId = spawnVehicle(args[1], { x = coords.x - math.sin(angle) * 5, y = coords.y + math.cos(angle) * 5, z = coords.z, h = heading })
    reply(src, netId and 'Vehicle spawned' or 'Not spawned: unknown vehicle, already out, or OneSync is off')
end, true)

-- storevehicle <vehicle id>
RegisterCommand('storevehicle', function(src, args)
    debugPrint('vehicle', 'storevehicle was used by source %s', src)
    reply(src, storeVehicle(args[1]) and 'Vehicle saved and removed' or 'That vehicle is not out')
end, true)
