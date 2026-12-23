-- Society / company accounts (server).
-- Adapters: esx_addonaccount (ESX) · Renewed-Banking · qb-banking · qb-management
--   Egy.GetSocietyMoney(job)                       -> number or nil (no banking resource)
--   Egy.AddSocietyMoney(job, amount, reason)       -> boolean
--   Egy.RemoveSocietyMoney(job, amount, reason)    -> boolean (false when not enough)
local U = Egy.utils
local fw = Egy.framework

local function esxAccount(job)
    local acc
    TriggerEvent('esx_addonaccount:getSharedAccount', 'society_' .. job, function(a) acc = a end)
    return acc
end

local function banking()
    if fw == 'esx' then return 'esx' end
    return U.firstStarted({ 'Renewed-Banking', 'qb-banking', 'qb-management' })
end

function Egy.GetSocietyMoney(job)
    local b = banking()
    if b == 'esx' then
        local acc = esxAccount(job)
        return acc and acc.money or nil
    elseif b == 'Renewed-Banking' then
        return exports['Renewed-Banking']:getAccountMoney(job)
    elseif b == 'qb-banking' then
        return exports['qb-banking']:GetAccountBalance(job)
    elseif b == 'qb-management' then
        return exports['qb-management']:GetAccount(job)
    end
    return nil
end

function Egy.AddSocietyMoney(job, amount, reason)
    if not U.isFinite(amount) or amount <= 0 then return false end
    local b = banking()
    if b == 'esx' then
        local acc = esxAccount(job)
        if not acc then return false end
        acc.addMoney(amount)
        return true
    elseif b == 'Renewed-Banking' then
        return exports['Renewed-Banking']:addAccountMoney(job, amount) ~= false
    elseif b == 'qb-banking' then
        return exports['qb-banking']:AddMoney(job, amount, reason or GetCurrentResourceName()) ~= false
    elseif b == 'qb-management' then
        return exports['qb-management']:AddMoney(job, amount) ~= false
    end
    return false
end

function Egy.RemoveSocietyMoney(job, amount, reason)
    if not U.isFinite(amount) or amount <= 0 then return false end
    local balance = Egy.GetSocietyMoney(job)
    if not balance or balance < amount then return false end
    local b = banking()
    if b == 'esx' then
        local acc = esxAccount(job)
        if not acc then return false end
        acc.removeMoney(amount)
        return true
    elseif b == 'Renewed-Banking' then
        return exports['Renewed-Banking']:removeAccountMoney(job, amount) ~= false
    elseif b == 'qb-banking' then
        return exports['qb-banking']:RemoveMoney(job, amount, reason or GetCurrentResourceName()) ~= false
    elseif b == 'qb-management' then
        return exports['qb-management']:RemoveMoney(job, amount) ~= false
    end
    return false
end
