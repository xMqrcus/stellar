RegisterNetEvent('nex_server:playerSpawned')
AddEventHandler('nex_server:playerSpawned', function()
   local _source = source

   -- Their playerdata may still be loading, mostly right after a resource restart
   local attempts = 0
   while not getPlayerBySource(_source) do
      attempts = attempts + 1
      if attempts > 300 or not GetPlayerName(_source) then
         print('No playerdata loaded for player ' .. _source)
         notify(_source, 'Dine data kunne ikke hentes. Prøv at tilslutte igen.', 'error', nil, 15000)
         return
      end
      Wait(100)
   end

   -- clothing is false if nothing is saved yet
   local player = getPlayerBySource(_source)
   debugPrint('clothing', 'source %s spawned, sending %s', _source, player.clothing and 'saved clothing' or 'no clothing, new character')
   TriggerClientEvent('nex_client:playerSpawned', _source, player.clothing, getStatus(player))
end)

local function saveClothing(player, clothing)
   player.clothing = clothing
   MySQL.update('UPDATE playerdata SET clothing = ? WHERE character_id = ?', {json.encode(clothing), player.characterId})
   debugPrint('clothing', 'saved clothing for character %s', player.characterId)
end

RegisterNetEvent('nex_server:registerPlayerAppearance')
AddEventHandler('nex_server:registerPlayerAppearance',function(data)
   local player = getPlayerBySource(source)
   -- Never overwrites clothing that is already saved
   if player and data and not player.clothing then
      saveClothing(player, data)
   else
      debugPrint('clothing', 'first clothing from source %s ignored, already saved or not loaded', source)
   end
end)

RegisterNetEvent('nex_server:savePlayerAppearance')
AddEventHandler('nex_server:savePlayerAppearance',function(data)
   local player = getPlayerBySource(source)
   if player and data then
      saveClothing(player, data)
   else
      debugPrint('clothing', 'clothing from source %s not saved, playerdata not loaded or no data', source)
   end
end)

CreateThread(function()
   while true do
      Wait(10 * 1000)
      TriggerClientEvent('nex_client:savePlayerAppearance', -1)
   end
end)