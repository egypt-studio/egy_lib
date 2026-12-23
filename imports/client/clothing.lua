-- Clothing / appearance (client).
-- Adapters: illenium-appearance · fivem-appearance · qb-clothing · esx skinchanger
--   Egy.GetAppearance()            -> appearance table (format depends on the clothing script)
--   Egy.SetAppearance(appearance)
--   Egy.SaveAppearance()           -> saves the CURRENT look through the clothing script
--   Egy.ApplyOutfit(outfit)        -> works with ANY clothing script (natives), not saved:
--        outfit = { components = { [11] = { 55, 0 }, [4] = { 35, 0 } }, props = { [0] = { 46, 0 } } }
--   Egy.SetHair(style, color, highlight)   (natives, then SaveAppearance to keep it)
local U = Egy.utils

local function clothingResource()
    local forced = GetConvar('egy:clothing', 'auto')
    if forced ~= 'auto' then return forced end
    return U.firstStarted({ 'illenium-appearance', 'fivem-appearance', 'qb-clothing', 'skinchanger' })
end
local clothing = clothingResource()

function Egy.GetAppearance()
    local ped = PlayerPedId()
    if clothing == 'illenium-appearance' or clothing == 'fivem-appearance' then
        return exports[clothing]:getPedAppearance(ped)
    elseif clothing == 'skinchanger' then
        return U.await(function(resolve) TriggerEvent('skinchanger:getSkin', resolve) end, 2000)
    end
    return nil
end

function Egy.SetAppearance(appearance)
    if not appearance then return end
    local ped = PlayerPedId()
    if clothing == 'illenium-appearance' or clothing == 'fivem-appearance' then
        exports[clothing]:setPedAppearance(ped, appearance)
    elseif clothing == 'skinchanger' then
        TriggerEvent('skinchanger:loadSkin', appearance)
    end
end

function Egy.SaveAppearance()
    if clothing == 'illenium-appearance' then
        TriggerServerEvent('illenium-appearance:server:saveAppearance', Egy.GetAppearance())
    elseif clothing == 'fivem-appearance' then
        TriggerServerEvent('fivem-appearance:save', Egy.GetAppearance())
    elseif clothing == 'qb-clothing' then
        TriggerEvent('qb-clothing:client:saveSkin') -- qb-clothing saves its current skin table
    elseif clothing == 'skinchanger' then
        TriggerEvent('skinchanger:getSkin', function(skin) TriggerServerEvent('esx_skin:save', skin) end)
    end
end

function Egy.ApplyOutfit(outfit, ped)   -- ped: optional (e.g. a local preview copy)
    ped = ped or PlayerPedId()
    for id, v in pairs(outfit.components or {}) do
        SetPedComponentVariation(ped, tonumber(id), v[1], v[2] or 0, 0)
    end
    for id, v in pairs(outfit.props or {}) do
        if v[1] == -1 then
            ClearPedProp(ped, tonumber(id))
        else
            SetPedPropIndex(ped, tonumber(id), v[1], v[2] or 0, true)
        end
    end
end

function Egy.SetHair(style, color, highlight)
    local ped = PlayerPedId()
    if style then SetPedComponentVariation(ped, 2, style, 0, 0) end
    if color then SetPedHairColor(ped, color, highlight or color) end
end

Egy.clothing = clothing
