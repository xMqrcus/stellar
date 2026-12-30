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
   appearance.hairColor1 = GetPedHairColor(player)
   appearance.hairColor2 = GetPedHairHighlightColor(player)
   appearance.eyeColor = GetPedEyeColor(player)

   -- Handle head overlays (if supported)
   appearance.overlays = {}
   for i = 0, 12 do
      local _, value, colorType, colorValue, secondColorValue, opacity = GetPedHeadOverlayData(player, i)
      table.insert(appearance.overlays, {
         overlayId = i,
         value = value,
         colorType = colorType,
         colorValue = colorValue,
         secondColorValue = secondColorValue,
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
    elseif appearanceLoaded and IsScreenFadedIn() then
        -- The screen is faded out while a respawn puts the default ped on
        local data = GetPlayerAppearance()
        TriggerServerEvent('nex_server:savePlayerAppearance', data)
        debugPrint('clothing', 'autosave sent')
    else
        debugPrint('clothing', 'autosave skipped, appearance loaded: %s, screen visible: %s', appearanceLoaded, IsScreenFadedIn())
    end
end)


function LoadPlayerAppearance(appearance)
   -- Load model (skin)
   local model = appearance.model
   RequestModel(model)
   while not HasModelLoaded(model) do
       Wait(0)
   end
   SetPlayerModel(PlayerId(), model)
   SetModelAsNoLongerNeeded(model)

   -- Changing the model creates a new ped
   local playerPed = PlayerPedId()

   debugPrint('clothing', 'loading model %s at %s, %s, %s, heading %s', model, appearance.coords.x, appearance.coords.y, appearance.coords.z, appearance.coords.h)
   SetEntityCoords(playerPed, appearance.coords.x, appearance.coords.y, appearance.coords.z)
   SetEntityHeading(playerPed, appearance.coords.h)

   -- The lists start at 1 but the game ids start at 0, so use the saved ids
   -- Load drawable variations (clothes, face features, etc.)
   for _, component in ipairs(appearance.components) do
       SetPedComponentVariation(playerPed, component.componentId, component.drawable, component.texture, component.palette)
   end

   -- Load props (hats, glasses, etc.)
   for _, prop in ipairs(appearance.props) do
       if prop.propIndex ~= -1 then
           SetPedPropIndex(playerPed, prop.propId, prop.propIndex, prop.propTexture, true)
       else
           ClearPedProp(playerPed, prop.propId) -- If no prop is set, clear it
       end
   end

   -- Load hair color (-1 means it could not be read)
   local hairColor = appearance.hairColor1
   if hairColor and hairColor >= 0 then
       SetPedHairColor(playerPed, hairColor, appearance.hairColor2 or hairColor)
   end

   -- Load head overlays (beard, makeup, etc.)
   for _, overlay in ipairs(appearance.overlays) do
       -- Older saves have no second color and their overlay values are mixed up, so skip them
       if overlay.secondColorValue then
           SetPedHeadOverlay(playerPed, overlay.overlayId, overlay.value, overlay.opacity + 0.0)
           SetPedHeadOverlayColor(playerPed, overlay.overlayId, overlay.colorType, overlay.colorValue, overlay.secondColorValue)
       end
   end

   -- Load eye color
   if appearance.eyeColor and appearance.eyeColor >= 0 then
       SetPedEyeColor(playerPed, appearance.eyeColor)
   end
end
