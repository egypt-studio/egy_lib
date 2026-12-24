-- Owned vehicles (server). Needs oxmysql (an egy_lib dependency).
--   Egy.GetVehicleOwner(plate)        -> identifier / citizenid or nil
--   Egy.IsVehicleOwner(src, plate, vehicle)  -> boolean (vehicle = server entity, needed on vRP)
--   Egy.SetVehicleLocked(vehicle, locked)    -> locks the doors and tells the framework's own lock system
--   Egy.GetVehicleByPlate(plate)      -> server vehicle entity near nobody in particular, or nil (OneSync)
local U = Egy.utils
local fw = Egy.framework

local queries = {
    esx  = 'SELECT `owner` AS owner FROM `owned_vehicles` WHERE `plate` = ? OR `plate` = ? LIMIT 1',
    qb   = 'SELECT `citizenid` AS owner FROM `player_vehicles` WHERE `plate` = ? OR `plate` = ? LIMIT 1',
    qbox = 'SELECT `citizenid` AS owner FROM `player_vehicles` WHERE `plate` = ? OR `plate` = ? LIMIT 1',
    ox   = 'SELECT `owner` AS owner FROM `vehicles` WHERE `plate` = ? OR `plate` = ? LIMIT 1',
    nd   = 'SELECT `owner` AS owner FROM `nd_vehicles` WHERE `plate` = ? OR `plate` = ? LIMIT 1',
}

local function scalar(query, params)
    local p = promise.new()
    exports.oxmysql:scalar(query, params, function(result) p:resolve(result) end)
    return Citizen.Await(p)
end

-- GTA pads plates to 8 chars; databases usually store them trimmed (ESX sometimes not).
function Egy.NormalizePlate(plate)
    return plate and U.trim(plate):upper() or nil
end

function Egy.GetVehicleOwner(plate)
    local q = queries[fw]
    plate = Egy.NormalizePlate(plate)
    if not q or not plate or plate == '' then return nil end
    local padded = plate .. string.rep(' ', math.max(0, 8 - #plate))
    local owner = scalar(q, { plate, padded })
    return owner and tostring(owner) or nil     -- ox / ND: numeric character id, same form as Egy.GetIdentifier
end

function Egy.IsVehicleOwner(src, plate, vehicle)
    if fw == 'vrp' then
        -- vRP saves cars by model, not by plate
        vehicle = vehicle or Egy.GetVehicleByPlate(plate)
        if not vehicle then return false end
        return exports.vrp:egyOwnsVehicle(src, Egy.NormalizePlate(GetVehicleNumberPlateText(vehicle)), GetEntityModel(vehicle)) == true
    end
    local id = Egy.GetIdentifier(src)
    return id ~= nil and Egy.GetVehicleOwner(plate) == id
end

--- First spawned vehicle with this plate (server-side entity list, OneSync).
function Egy.GetVehicleByPlate(plate)
    plate = Egy.NormalizePlate(plate)
    for _, veh in ipairs(GetAllVehicles()) do
        if Egy.NormalizePlate(GetVehicleNumberPlateText(veh)) == plate then return veh end
    end
end

--- The framework scripts keep their own copy of the lock: update it too, or their next key press is lost.
function Egy.SetVehicleLocked(vehicle, locked)
    if not vehicle or not DoesEntityExist(vehicle) then return false end
    locked = locked == true
    SetVehicleDoorsLocked(vehicle, locked and 2 or 1)
    local state = Entity(vehicle).state
    if fw == 'nd' then
        state:set('locked', locked, true)
    elseif GetResourceState('qbx_vehiclekeys') == 'started' then
        state:set('doorslockstate', locked and 2 or 1, true)
    end
    return true
end
