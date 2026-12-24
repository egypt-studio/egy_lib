-- Vehicle keys (server). Adapters: qbx_vehiclekeys · qb-vehiclekeys · wasabi_carlock · ND_Core
--   Egy.GiveKeys(src, plate, vehicle)   vehicle = server entity (needed by qbx_vehiclekeys)
--   Egy.RemoveKeys(src, plate, vehicle)
--   Egy.HasKeys(src, plate, vehicle)    -> true / false, or nil when the keys resource can't tell
-- ⚠ Export signatures of third-party key scripts change between versions:
--   verify on the test server before release (see README "Adapters status").
local U = Egy.utils

local function keysResource()
    local forced = GetConvar('egy:keys', 'auto')
    if forced ~= 'auto' then return forced end
    return U.firstStarted({ 'qbx_vehiclekeys', 'qb-vehiclekeys', 'wasabi_carlock' }) or (Egy.framework == 'nd' and 'ND_Core' or nil)
end

-- modelName is given on purpose: without it ND_Core asks the client and waits for the answer
local function ndAccess(src, plate, vehicle, access)
    vehicle = vehicle or Egy.GetVehicleByPlate(plate)
    if not vehicle then return false end
    exports.ND_Core:giveVehicleAccess(src, vehicle, access, { plate = plate, modelName = plate })
    return true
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
        -- the export has no distance limit; the old client event refuses vehicles further than 7.5 m
        if not pcall(function() exports['qb-vehiclekeys']:GiveKeys(src, plate) end) then
            TriggerClientEvent('vehiclekeys:client:SetOwner', src, plate)
        end
        return true
    elseif r == 'wasabi_carlock' then
        exports.wasabi_carlock:GiveKey(src, plate)
        return true
    elseif r == 'ND_Core' then
        return ndAccess(src, plate, vehicle, true)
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
        if not pcall(function() exports['qb-vehiclekeys']:RemoveKeys(src, plate) end) then
            TriggerClientEvent('qb-vehiclekeys:client:RemoveKeys', src, plate)
        end
        return true
    elseif r == 'wasabi_carlock' then
        exports.wasabi_carlock:RemoveKey(src, plate)
        return true
    elseif r == 'ND_Core' then
        return ndAccess(src, plate, vehicle, false)
    end
    return false
end

-- ND_Core keeps keys on the vehicle, or as an ox_inventory item (core:useInventoryForKeys)
local function ndHasKeys(src, plate, vehicle)
    vehicle = vehicle or Egy.GetVehicleByPlate(plate)
    if not vehicle then return false end
    local state = Entity(vehicle).state
    if GetConvarInt('core:useInventoryForKeys', 1) == 1 and GetResourceState('ox_inventory') == 'started' then
        local inv = exports.ox_inventory
        -- without a 'keys' item in ox_inventory, ND_Core only notes the key on the vehicle
        if inv:Items('keys') then
            return state.id ~= nil and inv:GetSlotIdWithItem(src, 'keys', { vehId = state.id, keyEnabled = true }) ~= nil
        end
    end
    local id = tonumber(Egy.GetIdentifier(src))
    local keys = state.keys
    return id ~= nil and type(keys) == 'table' and (keys[id] or keys[tostring(id)]) == true
end

function Egy.HasKeys(src, plate, vehicle)
    local r = keysResource()
    if r == 'qbx_vehiclekeys' then
        vehicle = vehicle or Egy.GetVehicleByPlate(plate)
        if not vehicle then return false end
        return exports.qbx_vehiclekeys:HasKeys(src, vehicle) == true
    elseif r == 'qb-vehiclekeys' then
        -- older versions have no server export: then we can't tell
        local ok, has = pcall(function() return exports['qb-vehiclekeys']:HasKeys(src, Egy.NormalizePlate(plate)) end)
        if ok then return has == true end
    elseif r == 'ND_Core' then
        return ndHasKeys(src, plate, vehicle)
    end
    return nil -- unknown: fall back to Egy.IsVehicleOwner
end
