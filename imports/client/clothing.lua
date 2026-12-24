-- Clothing / appearance (client).
-- Adapters: illenium-appearance · fivem-appearance · qb-clothing · esx skinchanger
--   Egy.GetAppearance()            -> appearance table (format depends on the clothing script)
--   Egy.SetAppearance(appearance)
--   Egy.SaveAppearance()           -> saves the CURRENT look through the clothing script
--   Egy.ApplyOutfit(outfit)        -> works with ANY clothing script (natives), not saved:
--        outfit = { components = { [11] = { 55, 0 }, [4] = { 35, 0 } }, props = { [0] = { 46, 0 } } }
--   Egy.SetHair(style, color, highlight)   (natives, doesn't save)
--   Egy.SaveLook(look, mode)       -> keeps a hair / makeup change. mode is what the server's
--                                     Egy.SaveLook returned. Paid changes should go through both.
--   Egy.LookSupport()              -> what the clothing script can store
local U = Egy.utils

local clothing = Egy.DetectClothing()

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

-- what the clothing script can store. With false the value is lost (or looks different)
-- on the next login, so a menu shouldn't offer it.
--   makeupPalette: blush and lipstick use the makeup colours (else the hair colours)
function Egy.LookSupport()
    if clothing == 'qb-clothing' then return { opacity = false, highlight = false, makeupPalette = false } end
    if clothing == 'skinchanger' then return { opacity = true, highlight = true, makeupPalette = false } end
    return { opacity = true, highlight = true, makeupPalette = true }
end

local LOOK_NAMES = { [1] = 'beard', [2] = 'eyebrows', [4] = 'makeup', [5] = 'blush', [8] = 'lipstick' }

-- skinchanger and qb-clothing keep their own copy of the look on the client. Without the new
-- values in it, their next change would put the old haircut back.
function Egy.SaveLook(look, mode)
    if clothing == 'skinchanger' then
        local skin = {
            hair_1 = look.hair.style, hair_2 = look.hair.texture or 0,
            hair_color_1 = look.hairColor.color, hair_color_2 = look.hairColor.highlight,
        }
        for id, o in pairs(look.overlays) do
            local name = LOOK_NAMES[id]
            if name then
                skin[name .. '_1'] = math.max(0, o.index)
                skin[name .. '_2'] = o.index < 0 and 0 or math.floor(o.opacity * 10 + 0.5)
                skin[name .. '_3'] = o.color
            end
        end
        for key, value in pairs(skin) do TriggerEvent('skinchanger:change', key, value) end
        TriggerEvent('skinchanger:getSkin', function(full) TriggerEvent('esx_skin:setLastSkin', full) end)
    elseif clothing == 'qb-clothing' then
        local data = { hair = { item = look.hair.style, texture = look.hairColor.color } }
        for id, o in pairs(look.overlays) do
            if LOOK_NAMES[id] then data[LOOK_NAMES[id]] = { item = o.index, texture = o.color } end
        end
        -- loadOutfit takes the necklace off when the outfit has none: keep the one worn now
        local ped = PlayerPedId()
        data.accessory = { item = GetPedDrawableVariation(ped, 7), texture = GetPedTextureVariation(ped, 7) }
        TriggerEvent('qb-clothing:client:loadOutfit', { outfitData = data })
    end
    if mode == 'client' then Egy.SaveAppearance() end
end

Egy.clothing = clothing
