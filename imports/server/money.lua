-- Money (server). account: 'cash' | 'bank' | 'dirty' (dirty is ESX black_money only)
--   Egy.GetMoney(src, account)                      -> number
--   Egy.AddMoney(src, account, amount, reason)      -> boolean
--   Egy.RemoveMoney(src, account, amount, reason)   -> boolean, false when not enough.
-- RemoveMoney checks and removes in the same tick (no await in between), so two
-- requests at once cannot both pass. ALWAYS use it instead of GetMoney + remove.
local U = Egy.utils
local fw = Egy.framework

-- ox_core bank: the character's default account
local function oxAccount(src)
    local p = Egy.GetRawPlayer(src)
    local acc = p and exports.ox_core:GetCharacterAccount(p.charId)
    return acc and acc.accountId
end
local function oxBank(src, method, amount, reason)
    local id = oxAccount(src)
    local r = id and exports.ox_core:CallAccount(id, method, { amount = amount, message = reason })
    return r ~= nil and r.success == true
end

local function accountName(account)
    return Egy.accounts[account or 'cash']
end

function Egy.GetMoney(src, account)
    local name = accountName(account)
    if not name then return 0 end
    if fw == 'qbox' then
        return exports.qbx_core:GetMoney(src, name) or 0
    elseif fw == 'vrp' then
        return exports.vrp:egyGetMoney(src, name)
    elseif fw == 'ox' then
        if name ~= 'bank' then return exports.ox_inventory:Search(src, 'count', name) or 0 end
        local id = oxAccount(src)
        return id and exports.ox_core:CallAccount(id, 'get', 'balance') or 0
    end
    local p = Egy.GetRawPlayer(src)
    if not p then return 0 end
    if fw == 'esx' then
        local acc = p.getAccount(name)
        return acc and acc.money or 0
    end
    if fw == 'nd' then return p[name] or 0 end
    return p.Functions.GetMoney(name) or 0
end

function Egy.AddMoney(src, account, amount, reason)
    local name = accountName(account)
    if not name or not U.isFinite(amount) or amount <= 0 then return false end
    reason = reason or GetCurrentResourceName()
    if fw == 'qbox' then
        return exports.qbx_core:AddMoney(src, name, amount, reason) ~= false
    elseif fw == 'vrp' then
        return exports.vrp:egyAddMoney(src, name, amount)
    elseif fw == 'ox' then
        if name == 'bank' then return oxBank(src, 'addBalance', amount, reason) end
        return exports.ox_inventory:AddItem(src, name, amount) == true
    end
    local p = Egy.GetRawPlayer(src)
    if not p then return false end
    if fw == 'esx' then
        p.addAccountMoney(name, amount, reason)
        return true
    end
    if fw == 'nd' then return p.addMoney(name, amount, reason) == true end
    return p.Functions.AddMoney(name, amount, reason) ~= false
end

function Egy.RemoveMoney(src, account, amount, reason)
    local name = accountName(account)
    if not name or not U.isFinite(amount) or amount <= 0 then return false end
    reason = reason or GetCurrentResourceName()
    if Egy.GetMoney(src, account) < amount then return false end
    if fw == 'qbox' then
        return exports.qbx_core:RemoveMoney(src, name, amount, reason) ~= false
    elseif fw == 'vrp' then
        return exports.vrp:egyRemoveMoney(src, name, amount)
    elseif fw == 'ox' then
        -- ox_core refuses to go below zero in the same query
        if name == 'bank' then return oxBank(src, 'removeBalance', amount, reason) end
        return exports.ox_inventory:RemoveItem(src, name, amount) == true
    end
    local p = Egy.GetRawPlayer(src)
    if not p then return false end
    if fw == 'esx' then
        p.removeAccountMoney(name, amount, reason)
        return true
    end
    if fw == 'nd' then return p.deductMoney(name, amount, reason) == true end
    return p.Functions.RemoveMoney(name, amount, reason) ~= false
end

--- Pays from cash first, then bank. Returns the account used or false.
function Egy.Pay(src, amount, reason)
    if Egy.RemoveMoney(src, 'cash', amount, reason) then return 'cash' end
    if Egy.RemoveMoney(src, 'bank', amount, reason) then return 'bank' end
    return false
end
