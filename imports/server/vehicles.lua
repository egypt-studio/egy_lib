-- Owned vehicles (server). Needs oxmysql (an egy_lib dependency).
--   Egy.GetVehicleOwner(plate)        -> identifier / citizenid or nil
--   Egy.IsVehicleOwner(src, plate)    -> boolean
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

function Egy.IsVehicleOwner(src, plate)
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
