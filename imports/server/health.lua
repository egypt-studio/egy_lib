-- Health (server).
--   Egy.Revive(src)   revives and heals the way the framework's own ambulance script does it, so its
--                     death state and injuries are cleared too. Returns false when nothing handled it.
--                     ox_core has no revive: false there, heal the ped yourself.
local U = Egy.utils
local fw = Egy.framework

function Egy.Revive(src)
    src = tonumber(src)
    if not src or not Egy.GetRawPlayer(src) then return false end
    if fw == 'esx' then
        if U.started('esx_death') then      -- newer ESX: the server keeps the death state
            local ok, revived = pcall(function() return exports.esx_death:Revive(src, 'revive') end)
            return ok and revived == true
        end
        if not U.started('esx_ambulancejob') then return false end
        TriggerClientEvent('esx_ambulancejob:revive', src)
        return true
    elseif fw == 'qb' then
        if not U.started('qb-ambulancejob') then return false end
        TriggerClientEvent('hospital:client:Revive', src)
        return true
    elseif fw == 'qbox' then
        if not U.started('qbx_medical') then return false end
        return (pcall(function() exports.qbx_medical:Revive(src) end))
    elseif fw == 'nd' then
        return (pcall(function() Egy.GetRawPlayer(src).revive() end))
    elseif fw == 'vrp' then
        return exports.vrp:egyRevive(src) == true
    end
    return false
end
