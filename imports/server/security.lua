-- Security helpers (server). Every egy script uses these in EVERY net event.
--   Egy.RateLimit(src, key, ms)              -> true when allowed (and records the call)
--   Egy.GetCoords(src)                       -> vector3 or nil (nil without OneSync)
--   Egy.IsNear(src, coords, maxDist, strict) -> boolean. Without OneSync: true, or false when strict
--   Egy.IsNearPlayer(src, target, maxDist)
--   Egy.Log(category, src, message, fields)  -> Discord through egy_lib (webhook from convars)
--   Egy.Flag(src, reason, data)              -> suspicious request: console + 'security' log
--   Egy.SecureEvent(name, opts, handler)     -> RegisterNetEvent with rate limit + job check built in
local U = Egy.utils

local buckets = {}

function Egy.RateLimit(src, key, ms)
    local k = ('%s:%s'):format(src, key)
    local now = GetGameTimer()
    local last = buckets[k]
    if last and now - last < (ms or 1000) then return false end
    buckets[k] = now
    return true
end

AddEventHandler('playerDropped', function()
    local prefix = tostring(source) .. ':'
    for k in pairs(buckets) do
        if k:sub(1, #prefix) == prefix then buckets[k] = nil end
    end
end)

function Egy.GetCoords(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local c = GetEntityCoords(ped)
    if c.x == 0.0 and c.y == 0.0 and c.z == 0.0 then return nil end -- no OneSync / not spawned
    return c
end

function Egy.IsNear(src, coords, maxDist, strict)
    local c = Egy.GetCoords(src)
    if not c then return not strict end
    coords = vector3(coords.x, coords.y, coords.z)
    return #(c - coords) <= maxDist
end

function Egy.IsNearPlayer(src, target, maxDist)
    local a, b = Egy.GetCoords(src), Egy.GetCoords(target)
    if not a or not b then return true end
    return #(a - b) <= maxDist
end

function Egy.Log(category, src, message, fields)
    exports.egy_lib:Log(GetCurrentResourceName(), category or 'general', src, message, fields)
end

function Egy.Flag(src, reason, data)
    local name = src and GetPlayerName(src) or '?'
    print(('^1[%s] suspicious request from %s (id %s): %s^0'):format(GetCurrentResourceName(), name, tostring(src), reason))
    Egy.Log('security', src, reason, data)
end

--[[
    Net event with the usual checks done for you:

    Egy.SecureEvent('egy_radio:join', {
        rateLimit = 1000,                 -- ms between two calls from one player
        jobs = { police = 0 },            -- optional job check (Egy.HasJob)
        onDuty = true,                    -- optional
        coords = vec3(...), distance = 5, -- optional: player must be near
    }, function(src, ...) ... end)

    Failing a check never runs the handler; job / distance failures are flagged.
]]
function Egy.SecureEvent(name, opts, handler)
    opts = opts or {}
    RegisterNetEvent(name, function(...)
        local src = source
        if opts.rateLimit ~= false and not Egy.RateLimit(src, name, opts.rateLimit or 500) then return end
        if opts.jobs and not Egy.HasJob(src, opts.jobs, nil, opts.onDuty) then
            return Egy.Flag(src, ('%s without the job'):format(name))
        end
        if opts.coords and not Egy.IsNear(src, opts.coords, opts.distance or 5.0) then
            return Egy.Flag(src, ('%s from too far'):format(name))
        end
        handler(src, ...)
    end)
end

Egy.ValidAmount = U.validAmount
