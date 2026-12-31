-- True once the saved appearance is on the ped. Saving before that would
-- overwrite the saved clothing with the default ped.
appearanceLoaded = false

AddEventHandler('playerSpawned', function()
    appearanceLoaded = false
    debugPrint('clothing', 'spawned, asking the server for clothing')
    TriggerServerEvent('nex_server:playerSpawned')
end)


RegisterNetEvent('nex_client:playerSpawned')
AddEventHandler('nex_client:playerSpawned', function(data, status)
    local player = PlayerId()
    appearanceLoaded = false

    -- Assuming the query results are returned in 'data'
    
    if data and data.model and IsModelInCdimage(data.model) then
        LoadPlayerAppearance(data)
    else
        debugPrint('clothing', 'no usable clothing saved, using the default model')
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

        local clothing = GetPlayerAppearance()
        TriggerServerEvent("nex_server:registerPlayerAppearance", clothing)
    end

    LoadPlayerStatus(status)

    appearanceLoaded = true
    debugPrint('clothing', 'appearance is ready, autosave is on')
end)

TriggerServerEvent('nex_server:playerSpawned')