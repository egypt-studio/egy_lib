-- vRP 2 adapter. This file does NOT run in egy_lib: vRP objects can't leave the vrp
-- resource, so egy_lib asks vRP to load it there (Proxy "vRP".loadScript). What it needs
-- from vRP is handed out as plain data through exports.vrp:egy*.
-- vRP keeps loaded scripts cached: after an egy_lib update restart the server, not only egy_lib.

local function userOf(src)
    local user = vRP.users_by_source[tonumber(src)]
    if user and user:isReady() and user.cdata then return user end
end

local function groupsOf(user)
    local out, cfg = {}, vRP.EXT.Group.cfg.groups
    for name in pairs(user.cdata.groups or {}) do
        local c = cfg[name] and cfg[name]._config or {}
        out[name] = { label = c.title or name, isJob = c.gtype == 'job' }
    end
    return out
end

-- clients can't read vRP groups: replicate them (UI only, the server re-checks everything)
local function sync(user)
    if not user or not user.cdata then return end
    Player(user.source).state:set('egy:groups', groupsOf(user), true)
end

exports('egyPlayer', function(src)
    local user = userOf(src)
    if not user then return nil end
    local id = user.identity or {}
    return { source = user.source, userId = user.id, charId = user.cid,
        firstname = id.firstname, lastname = id.name, groups = groupsOf(user) }
end)

exports('egySourceFromChar', function(cid)
    local user = vRP.users_by_cid[tonumber(cid)]
    return user and user.source
end)

exports('egyGetMoney', function(src, account)
    local user = userOf(src)
    if not user then return 0 end
    return (account == 'bank' and user:getBank() or account == 'cash' and user:getWallet()) or 0
end)

exports('egyAddMoney', function(src, account, amount)
    local user = userOf(src)
    if not user or type(amount) ~= 'number' or not (amount > 0) then return false end
    if account == 'bank' then user:giveBank(amount) return true end
    if account == 'cash' then user:giveWallet(amount) return true end
    return false
end)

-- check + remove in one call: nothing can run in between
exports('egyRemoveMoney', function(src, account, amount)
    local user = userOf(src)
    if not user or type(amount) ~= 'number' or not (amount > 0) then return false end
    if account == 'cash' then return user:tryPayment(amount) == true end
    if account == 'bank' and user:getBank() >= amount then
        user:setBank(user:getBank() - amount)
        return true
    end
    return false
end)

-- hair and makeup are part of the customization vRP reads from the ped every few seconds.
-- Read it now, so leaving right after paying keeps the new look.
exports('egySaveLook', function(src)
    local user = userOf(src)
    local state = user and vRP.EXT.PlayerState
    if not state then return false end
    Citizen.CreateThread(function()
        local cid, custom = user.cid, state.remote.getCustomization(user.source)
        if custom and user.cid == cid and user.cdata.state then user.cdata.state.customization = custom end
    end)
    return true
end)

-- vRP saves cars by model. A spawned one has the plate "P <registration>" or the custom plate
-- saved with the car, so plate and model together tell whose it is.
exports('egyOwnsVehicle', function(src, plate, model)
    local user = userOf(src)
    if not user or not plate or not vRP.EXT.Garage then return false end
    for name in pairs(user:getVehicles() or {}) do
        if GetHashKey(name) % 0x100000000 == model % 0x100000000 then   -- signed or unsigned
            local reg = user.identity and user.identity.registration
            if reg and plate == ('P ' .. reg):upper():sub(1, 8) then return true end
            local custom = (user:getVehicleState(name) or {}).customization
            local text = custom and custom.plate_txt
            return text ~= nil and plate == tostring(text):match('^%s*(.-)%s*$'):upper()
        end
    end
    return false
end)

-- items. Weapons are "wbody|WEAPON_X" and "wammo|WEAPON_X" in vRP.
exports('egyItemLabel', function(item)
    local def = vRP.EXT.Inventory and vRP.EXT.Inventory:computeItem(item)
    return def and def.name or nil
end)

exports('egyItemCount', function(src, item)
    local user = userOf(src)
    return user and user:getItemAmount(item) or 0
end)

-- a "Use" option in the item's inventory menu. Creates the item if cfg/items.lua doesn't have it.
local usable = {}
exports('egyRegisterUsable', function(item, cb)
    local inv = vRP.EXT.Inventory
    if not inv then return false end
    local known = usable[item] ~= nil
    usable[item] = cb                       -- a restarted script replaces its callback
    if known then return true end
    local old = inv.items[item]
    local build = old and old.menu_builder
    local function menu(args, m)
        if build then build(args, m) end
        m:addOption('Use', function(open)
            local user = open.user
            if user:getItemAmount(item) < 1 then return end
            user:closeMenus()
            pcall(usable[item], user.source)   -- the script may have stopped since
        end)
    end
    if old then
        old.menu_builder = menu
        inv.computed_items[item] = nil
    else
        inv:defineItem(item, (item:gsub('_', ' '):gsub('^%l', string.upper)), '', menu, 1)
    end
    return true
end)

exports('egyGiveItem', function(src, item, count, dry)
    local user = userOf(src)
    if not user or type(count) ~= 'number' or not (count > 0) then return false end
    return user:tryGiveItem(item, count, dry == true, true) == true
end)

exports('egyTakeItem', function(src, item, count)
    local user = userOf(src)
    if not user or type(count) ~= 'number' or not (count > 0) then return false end
    return user:tryTakeItem(item, count, false, true) == true
end)

-- weapons the player has equipped (vRP reads them from the ped every few seconds)
exports('egyHasWeapon', function(src, name)
    local user = userOf(src)
    if not user then return false end
    local held = user.cdata.state and user.cdata.state.weapons or {}
    return held[name] ~= nil or user:getItemAmount('wbody|' .. name) > 0
end)

-- an unequipped weapon is an item, an equipped one is only on the ped. Its ammo goes with it.
exports('egyTakeWeapon', function(src, name)
    local user = userOf(src)
    if not user then return false end
    if user:tryTakeItem('wbody|' .. name, 1, false, true) then return true end
    local held = vRP.EXT.PlayerState and vRP.EXT.PlayerState.remote.getWeapons(user.source)
    if not held or not held[name] then return false end
    RemoveWeaponFromPed(GetPlayerPed(user.source), GetHashKey(name))
    if user.cdata and user.cdata.state and user.cdata.state.weapons then user.cdata.state.weapons[name] = nil end
    return true
end)

-- health above the coma threshold ends the coma
exports('egyRevive', function(src)
    local user = userOf(src)
    if not user or not vRP.EXT.Survival then return false end
    vRP.EXT.Survival.remote._varyHealth(user.source, 200)
    return true
end)

exports('egyRegisterJob', function(name, label)
    local groups = vRP.EXT.Group.cfg.groups
    if groups[name] then return false end
    groups[name] = { _config = { title = label, gtype = 'job' }, name .. '.job' }
    -- characters loaded before this line already have the group saved: refresh their label
    for _, user in pairs(vRP.users) do sync(user) end
    return true
end)

local Bridge = class('egy_bridge', vRP.Extension)
Bridge.event = {}
function Bridge.event:playerJoinGroup(user) sync(user) end
function Bridge.event:playerLeaveGroup(user) sync(user) end
function Bridge.event:playerSpawn(user) sync(user) end
vRP:registerExtension(Bridge)
