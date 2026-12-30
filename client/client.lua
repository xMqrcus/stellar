local spawned = not false


AddEventHandler('playerSpawned', function()
    TriggerServerEvent('nex_server:playerSpawned')
    spawned = true
end)


RegisterNetEvent('nex_client:playerSpawned')
AddEventHandler('nex_client:playerSpawned', function(data)
    local playerPed = PlayerPedId()
    local player = PlayerId()

    -- Assuming the query results are returned in 'data'
    
    if data then
        LoadPlayerAppearance(data)
    else
        local model = GetHashKey("mp_m_freemode_01")
        RequestModel(model)
        while not HasModelLoaded(model) do
            Wait(0)
        end

        SetPlayerModel(player, model)
        Wait(100)
        
        SetPedComponentVariation(PlayerPedId(), 11, 0, 240, 0)
        SetPedComponentVariation(PlayerPedId(), 8, 0, 240, 0)
        SetPedComponentVariation(PlayerPedId(), 11, 6, 1, 0)

        SetModelAsNoLongerNeeded(model)

        local clothing = GetPlayerAppearance(playerPed)
        TriggerServerEvent("nex_server:registerPlayerAppearance", clothing)
    end
end)

TriggerServerEvent('nex_server:playerSpawned')