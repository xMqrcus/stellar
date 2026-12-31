-- Checks the mods of a vehicle: tuning, looks, colours and livery. Every one of them is listed in the README.

local numbers = {
    livery = 255, roofLivery = 255, wheelType = 20, windowTint = 10, plateStyle = 20, xenonColour = 12,
    primaryColour = 255, secondaryColour = 255, pearlColour = 255, wheelColour = 255,
    interiorColour = 255, dashboardColour = 255
}
local switches = { turbo = true, xenon = true, customTyres = true, bulletproofTyres = true }
local colours = { customPrimary = true, customSecondary = true, neonColour = true, tyreSmokeColour = true }
local neonSides = { 'left', 'right', 'front', 'back' }

local function toInteger(value, max)
    local number = type(value) == 'number' and math.tointeger(value)
    return number and number >= 0 and number <= max and number or nil
end

local function toColour(value)
    if type(value) ~= 'table' then
        return nil
    end
    local r, g, b = toInteger(value.r, 255), toInteger(value.g, 255), toInteger(value.b, 255)
    return r and g and b and { r = r, g = g, b = b } or nil
end

local function toNeon(value)
    if type(value) ~= 'table' then
        return nil
    end
    local neon = {}
    for _, side in ipairs(neonSides) do
        neon[side] = value[side] == true
    end
    return neon
end

-- The numbers are saved as text, because JSON lists can't have holes
local function toExtras(value)
    if type(value) ~= 'table' then
        return nil
    end
    local extras = {}
    for id, enabled in pairs(value) do
        local number = toInteger(tonumber(id), 20)
        if not number or type(enabled) ~= 'boolean' then
            return nil
        end
        extras[tostring(number)] = enabled
    end
    return extras
end

local function cleanMod(name, value)
    if vehicleParts[name] then
        return toInteger(value, 255)
    elseif numbers[name] then
        return toInteger(value, numbers[name])
    elseif switches[name] then
        return value == true or nil
    elseif colours[name] then
        return toColour(value)
    elseif name == 'neon' then
        return toNeon(value)
    elseif name == 'extras' then
        return toExtras(value)
    end
end

-- Returns the old mods with the changes added, or nil and the name of the one that is invalid.
-- false removes a mod, so the vehicle gets the standard part back.
function mergeMods(mods, changes)
    if type(changes) ~= 'table' then
        return nil, 'mods'
    end
    local result = deepCopy(mods)
    for name, value in pairs(changes) do
        local clean = nil
        if value ~= false then
            clean = cleanMod(name, value)
            if clean == nil then
                return nil, tostring(name)
            end
        end
        result[name] = clean
    end
    return result
end
