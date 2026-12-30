function GetPlayerAppearance(player)
   if not player then
       player = PlayerPedId() -- Default to current player ped
   end

   local appearance = {}

   -- Save model (skin)
   appearance.model = GetEntityModel(player)

   -- Save drawable variations (clothes, face features, etc.)
   appearance.components = {}
   for i = 0, 11 do
      table.insert(appearance.components, {
         componentId = i,
         drawable = GetPedDrawableVariation(player, i),
         texture = GetPedTextureVariation(player, i),
         palette = GetPedPaletteVariation(player, i)
      })
   end

   -- Save props (hats, glasses, etc.)
   appearance.props = {}
   for i = 0, 7 do
       table.insert(appearance.props, {
           propId = i,
           propIndex = GetPedPropIndex(player, i),
           propTexture = GetPedPropTextureIndex(player, i)
       })
   end

   -- Store other appearance attributes
   appearance.hairColor1, appearance.hairColor2 = GetPedHairColor(player)
   appearance.eyeColor = GetPedEyeColor(player)

   -- Handle head overlays (if supported)
   appearance.overlays = {}
   for i = 0, 12 do
      local value, colorType, colorValue, opacity = GetPedHeadOverlayData(player, i)
      table.insert(appearance.overlays, {
         overlayId = i,
         value = value,
         colorType = colorType,
         colorValue = colorValue,
         opacity = opacity
      })
   end

   appearance.coords = {}
   appearance.coords.x,appearance.coords.y,appearance.coords.z = table.unpack(GetEntityCoords(player))
   appearance.coords.h = GetEntityHeading(player)

   return appearance
end

RegisterNetEvent('nex_client:savePlayerAppearance')
AddEventHandler('nex_client:savePlayerAppearance',function(data)
    if data then
        TriggerServerEvent('nex_server:savePlayerAppearance', data)
    else
        local data = GetPlayerAppearance()
        TriggerServerEvent('nex_server:savePlayerAppearance', data)
    end
end)


function LoadPlayerAppearance(appearance)
   local playerPed = PlayerPedId()

   -- Load model (skin)
   local model = appearance.model
   RequestModel(model)
   while not HasModelLoaded(model) do
       Wait(0)
   end
   SetPlayerModel(playerPed, model)
   SetModelAsNoLongerNeeded(model)

   print(appearance.coords.x, appearance.coords.y, appearance.coords.z, appearance.coords.h)
   SetEntityCoords(playerPed, appearance.coords.x, appearance.coords.y, appearance.coords.z)
   SetEntityHeading(playerPed, appearance.coords.h)

   -- Load drawable variations (clothes, face features, etc.)
   for i = 0, 11 do
       if appearance.components[i] then
           SetPedComponentVariation(playerPed, i, appearance.components[i].drawable, appearance.components[i].texture, appearance.components[i].palette)
       end
   end

   -- Load props (hats, glasses, etc.)
   for i = 0, 7 do
       if appearance.props[i] and appearance.props[i].propIndex ~= -1 then
           SetPedPropIndex(playerPed, i, appearance.props[i].propIndex, appearance.props[i].propTexture, true)
       else
           ClearPedProp(playerPed, i) -- If no prop is set, clear it
       end
   end

   -- Load hair color
   SetPedHairColor(playerPed, appearance.hairColor1, appearance.hairColor2)

   -- Load head overlays (tattoos, makeup, etc.)
   for i = 0, 12 do
       if appearance.overlays[i] then
           SetPedHeadOverlay(playerPed, i, appearance.overlays[i].value and 1 or 0, appearance.overlays[i].opacity)
           SetPedHeadOverlayColor(playerPed, i, appearance.overlays[i].colorType, appearance.overlays[i].colorValue, appearance.overlays[i].colorValue)
       end
   end

   -- Load eye color
   if appearance.eyeColor then
       SetPedEyeColor(playerPed, appearance.eyeColor)
   end
end