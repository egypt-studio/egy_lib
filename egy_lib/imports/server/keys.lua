-- Vehicle keys (server). Adapters: qbx_vehiclekeys · qb-vehiclekeys · wasabi_carlock
--   Egy.GiveKeys(src, plate, vehicle)   vehicle = server entity (needed by qbx_vehiclekeys)
--   Egy.RemoveKeys(src, plate, vehicle)
--   Egy.HasKeys(src, plate, vehicle)    -> true / false, or nil when the keys resource can't tell
-- ⚠ Export signatures of third-party key scripts change between versions:
--   verify on the test server before release (see README "Adapters status").
local U = Egy.utils

local function keysResource()
    local forced = GetConvar('egy:keys', 'auto')
    if forced ~= 'auto' then return forced end
    return U.firstStarted({ 'qbx_vehiclekeys', 'qb-vehiclekeys', 'wasabi_carlock' })
end

function Egy.GiveKeys(src, plate, vehicle)
    plate = Egy.NormalizePlate(plate)
    local r = keysResource()
    if r == 'qbx_vehiclekeys' then
        vehicle = vehicle or Egy.GetVehicleByPlate(plate)
        if not vehicle then return false end
        exports.qbx_vehiclekeys:GiveKeys(src, vehicle)
        return true
    elseif r == 'qb-vehiclekeys' then
        TriggerClientEvent('vehiclekeys:client:SetOwner', src, plate)
        return true
    elseif r == 'wasabi_carlock' then
        exports.wasabi_carlock:GiveKey(src, plate)
        return true
    end
    return false
end

function Egy.RemoveKeys(src, plate, vehicle)
    plate = Egy.NormalizePlate(plate)
    local r = keysResource()
    if r == 'qbx_vehiclekeys' then
        vehicle = vehicle or Egy.GetVehicleByPlate(plate)
        if not vehicle then return false end
        exports.qbx_vehiclekeys:RemoveKeys(src, vehicle)
        return true
    elseif r == 'qb-vehiclekeys' then
        TriggerClientEvent('qb-vehiclekeys:client:RemoveKeys', src, plate)
        return true
    elseif r == 'wasabi_carlock' then
        exports.wasabi_carlock:RemoveKey(src, plate)
        return true
    end
    return false
end

function Egy.HasKeys(src, plate, vehicle)
    local r = keysResource()
    if r == 'qbx_vehiclekeys' then
        vehicle = vehicle or Egy.GetVehicleByPlate(plate)
        if not vehicle then return false end
        return exports.qbx_vehiclekeys:HasKeys(src, vehicle) == true
    end
    return nil -- unknown: fall back to Egy.IsVehicleOwner
end
