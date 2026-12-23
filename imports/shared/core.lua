-- Framework / inventory detection. Egy.framework, Egy.inventory, Egy.getCore()
-- Order matters: Qbox also provides 'qb-core', so it is checked first.
local U = Egy.utils

local function detectFramework()
    local forced = GetConvar('egy:framework', 'auto')
    if forced ~= 'auto' then return forced end
    if U.started('qbx_core') then return 'qbox' end
    if U.started('qb-core') then return 'qb' end
    if U.started('es_extended') then return 'esx' end
    return 'standalone'
end

local function detectInventory(framework)
    local forced = GetConvar('egy:inventory', 'auto')
    if forced ~= 'auto' then return forced end
    if U.started('ox_inventory') then return 'ox' end
    if U.started('qs-inventory') then return 'qs' end
    if U.started('qb-inventory') or U.started('ps-inventory') or U.started('lj-inventory') then return 'qb' end
    return 'core'   -- the framework's own inventory (ESX default, QB player functions)
end

Egy.framework = detectFramework()
Egy.inventory = detectInventory(Egy.framework)

local core
--- The framework's core object (ESX / QBCore). Qbox: nil (use exports.qbx_core).
function Egy.getCore()
    if core ~= nil then return core or nil end
    local fw = Egy.framework
    if fw == 'esx' then
        core = exports.es_extended:getSharedObject()
    elseif fw == 'qb' then
        core = exports['qb-core']:GetCoreObject()
    else
        core = false
    end
    return core or nil
end

-- Accounts are named differently per framework. Egy uses: cash | bank | dirty
Egy.accounts = ({
    esx  = { cash = 'money', bank = 'bank', dirty = 'black_money' },
    qb   = { cash = 'cash',  bank = 'bank' },
    qbox = { cash = 'cash',  bank = 'bank' },
})[Egy.framework] or {}

if Egy.framework == 'standalone' and Egy.context == 'server' then
    U.warn('no framework found (es_extended / qb-core / qbx_core). Player, money and job functions will return defaults.')
end
