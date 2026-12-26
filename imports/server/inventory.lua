-- Inventory (server). Adapters: ox_inventory | qs-inventory | qb-inventory (& forks) | core (ESX / QB player functions, vRP)
--   Egy.GetItemCount(src, item)                     -> number
--   Egy.HasItem(src, item, count)                   -> boolean
--   Egy.CanCarry(src, item, count)                  -> boolean
--   Egy.AddItem(src, item, count, metadata)         -> boolean
--   Egy.RemoveItem(src, item, count, metadata)      -> boolean (false when the player has less)
--   Egy.ItemExists(item)                            -> boolean (true when the inventory can't tell)
--   Egy.RegisterUsable(item, function(src, itemData) end)
--   Egy.GetItemLabel(item)  /  Egy.GetItemImage(item)  (nui:// url or nil)
local U = Egy.utils
local fw, inv = Egy.framework, Egy.inventory

local function qbPlayer(src)
    local p = Egy.GetRawPlayer(src)
    return p and p.Functions and p or nil
end

function Egy.GetItemCount(src, item)
    if inv == 'ox' then
        return exports.ox_inventory:Search(src, 'count', item) or 0
    elseif inv == 'qs' then
        return exports['qs-inventory']:GetItemTotalAmount(src, item) or 0
    end
    if fw == 'vrp' then return exports.vrp:egyItemCount(src, item) end
    if fw == 'esx' then
        local p = Egy.GetRawPlayer(src)
        local it = p and p.getInventoryItem(item)
        return it and (it.count or 0) or 0
    end
    local p = qbPlayer(src)
    if not p then return 0 end
    -- sum every slot (GetItemByName only returns the first one)
    local total = 0
    local items = p.Functions.GetItemsByName and p.Functions.GetItemsByName(item)
    if items then
        for _, it in pairs(items) do total = total + (it.amount or it.count or 0) end
        return total
    end
    local it = p.Functions.GetItemByName(item)
    return it and (it.amount or 0) or 0
end

function Egy.HasItem(src, item, count)
    return Egy.GetItemCount(src, item) >= (count or 1)
end

function Egy.CanCarry(src, item, count)
    count = count or 1
    if inv == 'ox' then
        return exports.ox_inventory:CanCarryItem(src, item, count) == true
    elseif inv == 'qs' then
        return exports['qs-inventory']:CanCarryItem(src, item, count) == true
    elseif inv == 'qb' then
        local ok, res = pcall(function() return exports['qb-inventory']:CanAddItem(src, item, count) end)
        if ok and res ~= nil then return res == true end
        return true
    end
    if fw == 'vrp' then return exports.vrp:egyGiveItem(src, item, count, true) end
    if fw == 'esx' then
        local p = Egy.GetRawPlayer(src)
        if p and p.canCarryItem then return p.canCarryItem(item, count) == true end
    end
    return true
end

function Egy.AddItem(src, item, count, metadata)
    count = count or 1
    if not U.validAmount(count) then return false end
    if inv == 'ox' then
        return exports.ox_inventory:AddItem(src, item, count, metadata) == true
    elseif inv == 'qs' then
        return exports['qs-inventory']:AddItem(src, item, count, nil, metadata) == true
    end
    if fw == 'vrp' then return exports.vrp:egyGiveItem(src, item, count) end
    if fw == 'esx' then
        local p = Egy.GetRawPlayer(src)
        if not p then return false end
        if p.canCarryItem and not p.canCarryItem(item, count) then return false end
        p.addInventoryItem(item, count)
        return true
    end
    local p = qbPlayer(src)
    if not p then return false end
    local ok = p.Functions.AddItem(item, count, false, metadata)
    if ok and fw == 'qb' then
        local shared = Egy.getCore().Shared.Items[item]
        if shared then TriggerClientEvent('inventory:client:ItemBox', src, shared, 'add', count) end
    end
    return ok == true
end

function Egy.RemoveItem(src, item, count, metadata)
    count = count or 1
    if not U.validAmount(count) then return false end
    if Egy.GetItemCount(src, item) < count then return false end
    if inv == 'ox' then
        return exports.ox_inventory:RemoveItem(src, item, count, metadata) == true
    elseif inv == 'qs' then
        return exports['qs-inventory']:RemoveItem(src, item, count) == true
    end
    if fw == 'vrp' then return exports.vrp:egyTakeItem(src, item, count) end
    if fw == 'esx' then
        local p = Egy.GetRawPlayer(src)
        if not p then return false end
        p.removeInventoryItem(item, count)
        return true
    end
    local p = qbPlayer(src)
    if not p then return false end
    local ok = p.Functions.RemoveItem(item, count)
    if ok and fw == 'qb' then
        local shared = Egy.getCore().Shared.Items[item]
        if shared then TriggerClientEvent('inventory:client:ItemBox', src, shared, 'remove', count) end
    end
    return ok == true
end

--- cb(src, itemData). Works with ox_inventory too: ox calls the framework's usable items.
function Egy.RegisterUsable(item, cb)
    if fw == 'esx' then
        Egy.getCore().RegisterUsableItem(item, function(source, _, itemData) cb(source, itemData) end)
    elseif fw == 'qb' then
        Egy.getCore().Functions.CreateUseableItem(item, function(source, itemData) cb(source, itemData) end)
    elseif fw == 'qbox' then
        exports.qbx_core:CreateUseableItem(item, function(source, itemData) cb(source, itemData) end)
    elseif fw == 'vrp' then
        exports.vrp:egyRegisterUsable(item, function(source) cb(source, { name = item }) end)
    elseif inv == 'ox' then
        -- ox_core and ND_Core have no usable items of their own
        AddEventHandler('ox_inventory:usedItem', function(source, name, slot, metadata)
            if name == item then cb(source, { name = name, slot = slot, metadata = metadata or nil }) end
        end)
    else
        U.warn('RegisterUsable(%s): no framework', item)
    end
end

local labelCache = {}
function Egy.GetItemLabel(item)
    if labelCache[item] then return labelCache[item] end
    local label
    if inv == 'ox' then
        local data = exports.ox_inventory:Items(item)
        label = data and data.label
    end
    if not label and fw == 'vrp' then label = exports.vrp:egyItemLabel(item) end
    if not label then
        local c = Egy.getCore()
        if fw == 'esx' and c then
            label = c.GetItemLabel and c.GetItemLabel(item)
        elseif fw == 'qb' and c then
            label = c.Shared.Items[item] and c.Shared.Items[item].label
        end
    end
    label = label or (item:gsub('_', ' '):gsub('^%l', string.upper))
    labelCache[item] = label
    return label
end

--- Is the item set up in the inventory? Weapons count too.
function Egy.ItemExists(item)
    local c = Egy.getCore()
    if Egy.IsWeapon(item) then
        if inv == 'ox' then return exports.ox_inventory:Items(item:upper()) ~= nil end
        if fw == 'qb' and c then return c.Shared.Items[item:lower()] ~= nil end
        return true
    end
    if inv == 'ox' then return exports.ox_inventory:Items(item) ~= nil end
    if fw == 'vrp' then return exports.vrp:egyItemLabel(item) ~= nil end
    if fw == 'qb' and c then return c.Shared.Items[item] ~= nil end
    if fw == 'esx' and inv == 'core' and c and type(c.Items) == 'table' then return c.Items[item] ~= nil end
    return true
end

local imagePath = {
    ox = 'nui://ox_inventory/web/images/%s.png',
    qs = 'nui://qs-inventory/html/images/%s.png',
    qb = 'nui://qb-inventory/html/images/%s.png',
}
function Egy.GetItemImage(item)
    local path = imagePath[inv]
    return path and path:format(item) or nil
end

-- ── weapons ──────────────────────────────────────────────────────────────────
-- ox_inventory / qs / qb: weapons are items ('WEAPON_PISTOL' on ox, 'weapon_pistol' on qb / qs).
-- ESX without ox_inventory: weapons live in the loadout (xPlayer.addWeapon).
--   Egy.GiveWeapon(src, 'WEAPON_PISTOL', ammo)   Egy.RemoveWeapon(src, name)   Egy.HasWeapon(src, name)
local function weaponItem(name)
    if inv == 'ox' then return name:upper() end
    if fw == 'vrp' then return 'wbody|' .. name:upper() end
    return name:lower()
end
local function esxLoadout() return fw == 'esx' and inv == 'core' end

function Egy.HasWeapon(src, name)
    if esxLoadout() then
        local p = Egy.GetRawPlayer(src)
        return p ~= nil and p.hasWeapon(name:upper()) == true
    end
    if fw == 'vrp' then return exports.vrp:egyHasWeapon(src, name:upper()) end
    return Egy.GetItemCount(src, weaponItem(name)) > 0
end

function Egy.GiveWeapon(src, name, ammo)
    if esxLoadout() then
        local p = Egy.GetRawPlayer(src)
        if not p or p.hasWeapon(name:upper()) then return false end
        p.addWeapon(name:upper(), ammo or 0)
        return true
    end
    if fw == 'vrp' then
        if not Egy.AddItem(src, weaponItem(name), 1) then return false end
        if ammo and ammo > 0 then Egy.AddItem(src, 'wammo|' .. name:upper(), ammo) end
        return true
    end
    local meta = ammo and ammo > 0 and { ammo = ammo } or nil
    return Egy.AddItem(src, weaponItem(name), 1, meta)
end

function Egy.RemoveWeapon(src, name)
    if esxLoadout() then
        local p = Egy.GetRawPlayer(src)
        if not p or not p.hasWeapon(name:upper()) then return false end
        p.removeWeapon(name:upper())
        return true
    end
    if fw == 'vrp' then return exports.vrp:egyTakeWeapon(src, name:upper()) == true end
    return Egy.RemoveItem(src, weaponItem(name), 1)
end

function Egy.IsWeapon(name)
    return type(name) == 'string' and name:upper():sub(1, 7) == 'WEAPON_'
end
