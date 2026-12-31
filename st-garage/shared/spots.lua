-- How close another vehicle can be before a spot counts as taken. The spots at Legion Square
-- are less than 3 meters apart, so a higher number would also count the one next to it.
local SPOT_RADIUS = 2.0

-- vehicles is every vehicle to look at: GetAllVehicles() on the server, GetGamePool('CVehicle') on the client
function isSpotFree(spot, vehicles)
    local position = vector3(spot.x, spot.y, spot.z)
    for _, vehicle in ipairs(vehicles) do
        if #(GetEntityCoords(vehicle) - position) < SPOT_RADIUS then
            return false
        end
    end
    return true
end
