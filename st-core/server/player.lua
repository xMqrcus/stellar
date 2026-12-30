RegisterNetEvent('nex_server:playerSpawned')
AddEventHandler('nex_server:playerSpawned', function()
   local _source = source
   local id = getUserId(_source)
   if not id then
      print('No user found for player ' .. _source)
      return
   end

   -- Fetch the clothing data from the database for the given user
   local result = MySQL.Sync.fetchAll('SELECT clothing FROM playerdata WHERE id = ?', {id})

   -- Check if we have valid data
   if result and #result > 0 and result[1].clothing then
      -- Decode the clothing JSON string from the database
      local clothing = json.decode(result[1].clothing)
      
      if clothing then
         -- If the clothing data is successfully decoded, send it to the client
         TriggerClientEvent('nex_client:playerSpawned', _source, clothing)
      else
         -- Send a false flag to indicate no valid appearance data
         TriggerClientEvent('nex_client:playerSpawned', _source, false)
      end
   else
      print('No clothing data for UID ' .. id)
      -- Send false if there’s no clothing data in the database
      TriggerClientEvent('nex_client:playerSpawned', _source, false)
   end
end)

RegisterNetEvent('nex_server:registerPlayerAppearance')
AddEventHandler('nex_server:registerPlayerAppearance',function(data)
   local _source = source
   local id = getUserId(_source)
   if id and data then
      -- Never overwrites clothing that is already saved
      MySQL.query('INSERT INTO playerdata(id, clothing) VALUES(?, ?) ON DUPLICATE KEY UPDATE clothing = COALESCE(clothing, VALUES(clothing))', {id, json.encode(data)})
   end
end)

RegisterNetEvent('nex_server:savePlayerAppearance')
AddEventHandler('nex_server:savePlayerAppearance',function(data)
   local _source = source
   local id = getUserId(_source)
   if id and data then
      local player = getPlayer(_source)
      if player then
         player.clothing = data
      end

      -- Creates the row if it is missing, a plain UPDATE would save nothing
      MySQL.query('INSERT INTO playerdata(id, clothing) VALUES(?, ?) ON DUPLICATE KEY UPDATE clothing = VALUES(clothing)', {id, json.encode(data)})
   end
end)

CreateThread(function()
   while true do
      Wait(10 * 1000)
      TriggerClientEvent('nex_client:savePlayerAppearance', -1)
   end
end)