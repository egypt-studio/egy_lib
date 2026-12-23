-- Old resource names keep working after an upgrade (v2 -> v3).
--   Egy.ProvideExport('konar_radio', 'GiveRadioChannelAccess', fn)
-- makes exports['konar_radio']:GiveRadioChannelAccess(...) reach fn in this resource
-- (the same mechanism Qbox uses for exports['qb-core']). The first call from each
-- caller prints a deprecation line so server owners know what to update.

local warned = {}

function Egy.ProvideExport(oldResource, name, fn)
    local here = GetCurrentResourceName()
    AddEventHandler(('__cfx_export_%s_%s'):format(oldResource, name), function(setCB)
        setCB(function(...)
            local caller = GetInvokingResource() or '?'
            local key = oldResource .. '.' .. name .. '.' .. caller
            if not warned[key] then
                warned[key] = true
                print(('^3[%s] %s uses exports[\'%s\']:%s (old name). Change it to exports.%s:%s^0')
                    :format(here, caller, oldResource, name, here, name))
            end
            return fn(...)
        end)
    end)
end
