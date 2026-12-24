-- Saving a hair / makeup change (server).
--   Egy.SaveLook(src, look) -> 'saved'   stored by the server
--                              'client'  the clothing script only saves from the client:
--                                        call Egy.SaveLook(look, 'client') there
--                              false     not stored (give the money back)
--   look = { hair = { style, texture }, hairColor = { color, highlight },
--            overlays = { [overlayId] = { index (-1 = none), opacity (0-1), color } } }
-- Only hair and head overlays are taken from the client. Clothes, face and tattoos come
-- from what is already stored. Newer esx_skin and illenium-appearance versions drop hair
-- from a plain client save, so the server has to be part of it.
local U = Egy.utils
local fw = Egy.framework

local OVERLAYS = {   -- id -> name in each clothing script
    [1] = { esx = 'beard', qb = 'beard', app = 'beard' },
    [2] = { esx = 'eyebrows', qb = 'eyebrows', app = 'eyebrows' },
    [4] = { esx = 'makeup', qb = 'makeup', app = 'makeUp' },
    [5] = { esx = 'blush', qb = 'blush', app = 'blush' },
    [8] = { esx = 'lipstick', qb = 'lipstick', app = 'lipstick' },
}

local function int(v, min, max)
    v = tonumber(v)
    if not v or not U.isFinite(v) then return nil end
    v = math.floor(v)
    return v >= min and v <= max and v or nil
end

--- a clean copy with only the fields above, or nil when something is wrong
function Egy.CheckLook(look)
    if type(look) ~= 'table' or type(look.hair) ~= 'table' or type(look.hairColor) ~= 'table' or type(look.overlays) ~= 'table' then return nil end
    local out = {
        hair = { style = int(look.hair.style, 0, 4095), texture = int(look.hair.texture or 0, 0, 255) },
        hairColor = { color = int(look.hairColor.color, 0, 255), highlight = int(look.hairColor.highlight, 0, 255) },
        overlays = {},
    }
    if not (out.hair.style and out.hair.texture and out.hairColor.color and out.hairColor.highlight) then return nil end
    for key, o in pairs(look.overlays) do
        local id = tonumber(key)
        if not id or not OVERLAYS[id] or type(o) ~= 'table' then return nil end
        local index, color, opacity = int(o.index, -1, 254), int(o.color or 0, 0, 255), tonumber(o.opacity)
        if not index or not color or not opacity or not U.isFinite(opacity) then return nil end
        out.overlays[id] = { index = index, color = color, opacity = math.max(0.0, math.min(1.0, opacity)) }
    end
    return out
end

local function call(resource, fn, ...)
    local args = { ... }
    return pcall(function() return exports[resource][fn](exports[resource], table.unpack(args)) end)
end

local function saveEsxSkin(src, look)
    local ok, stored, ready = call('esx_skin', 'GetSkin', src)
    if not ok then return 'client' end          -- older esx_skin: no server exports
    if not stored or ready == false then return false end
    local skin = {}
    for k, v in pairs(stored) do skin[k] = v end
    skin.hair_1, skin.hair_2 = look.hair.style, look.hair.texture
    skin.hair_color_1, skin.hair_color_2 = look.hairColor.color, look.hairColor.highlight
    for id, o in pairs(look.overlays) do
        local name = OVERLAYS[id].esx
        skin[name .. '_1'] = math.max(0, o.index)
        skin[name .. '_2'] = o.index < 0 and 0 or math.floor(o.opacity * 10 + 0.5)
        skin[name .. '_3'] = o.color
    end
    local p, done = promise.new(), false
    local function finish(r) if not done then done = true; p:resolve(r) end end
    local sent, accepted = call('esx_skin', 'SaveSkin', src, skin, function(saved) finish(saved == true) end)
    if not sent then return 'client' end
    if accepted == false then finish(false) end
    SetTimeout(8000, function() finish(false) end)
    return Citizen.Await(p) and 'saved' or false
end

local function saveQbClothing(src, look)
    local id = Egy.GetIdentifier(src)
    if not id then return false end
    local function query(sql, params)
        local p = promise.new()
        exports.oxmysql:query(sql, params, function(r) p:resolve(r) end)
        return Citizen.Await(p)
    end
    local rows = query('SELECT skin FROM playerskins WHERE citizenid = ? AND active = 1 LIMIT 1', { id })
    local skin = rows and rows[1] and rows[1].skin
    if type(skin) == 'string' then skin = json.decode(skin) end
    if type(skin) ~= 'table' then return false end
    local function put(name, item, texture)
        skin[name] = skin[name] or {}
        skin[name].item, skin[name].texture = item, texture
    end
    put('hair', look.hair.style, look.hairColor.color)
    for overlay, o in pairs(look.overlays) do put(OVERLAYS[overlay].qb, o.index, o.color) end
    return query('UPDATE playerskins SET skin = ? WHERE citizenid = ? AND active = 1', { json.encode(skin), id }) and 'saved' or false
end

-- ND_Core keeps the fivem-appearance data in the character's metadata
local function saveNd(src, look)
    local p = Egy.GetRawPlayer(src)
    local clothing = p and p.metadata and p.metadata.clothing
    if type(clothing) ~= 'table' or not next(clothing) then return false end
    local a = type(clothing.appearance) == 'table' and clothing.appearance or clothing
    a.hair = a.hair or {}
    a.hair.style, a.hair.color, a.hair.highlight = look.hair.style, look.hairColor.color, look.hairColor.highlight
    a.headOverlays = a.headOverlays or {}
    for id, o in pairs(look.overlays) do
        a.headOverlays[OVERLAYS[id].app] = { style = math.max(0, o.index), opacity = o.index < 0 and 0 or o.opacity, color = o.color }
    end
    for _, c in ipairs(a.components or {}) do
        if c.component_id == 2 then c.drawable, c.texture = look.hair.style, look.hair.texture end
    end
    p.setMetadata('clothing', clothing)
    return 'saved'
end

function Egy.SaveLook(src, look)
    look = Egy.CheckLook(look)
    if not look then return false end
    local clothing = Egy.DetectClothing()
    if clothing == 'skinchanger' then return saveEsxSkin(src, look) end
    if clothing == 'qb-clothing' then return saveQbClothing(src, look) end
    if fw == 'nd' and clothing == 'fivem-appearance' then return saveNd(src, look) end
    if clothing == 'illenium-appearance' then
        -- 6.0+ keeps only clothes from a client save unless the server opens an edit window.
        -- Older versions don't have the export and save everything.
        call(clothing, 'allowAppearanceEdit', src, 10)
        return 'client'
    end
    if fw == 'vrp' then return exports.vrp:egySaveLook(src) and 'saved' or false end
    return 'client'
end
