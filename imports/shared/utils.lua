-- Small helpers used by every module. Egy.utils.*
local U = {}

function U.started(resource)
    return GetResourceState(resource) == 'started'
end

-- first resource of the list that is started, or nil
function U.firstStarted(list)
    for _, name in ipairs(list) do
        if GetResourceState(name) == 'started' then return name end
    end
end

function U.trim(s)
    if s == nil then return nil end
    return (tostring(s):gsub('^%s+', ''):gsub('%s+$', ''))
end

function U.isFinite(n)
    return type(n) == 'number' and n == n and n ~= math.huge and n ~= -math.huge
end

-- positive whole number, optional max. Use it on every amount a client sends.
function U.validAmount(n, max)
    n = tonumber(n)
    if not U.isFinite(n) or n <= 0 or n ~= math.floor(n) then return false end
    if max and n > max then return false end
    return true
end

function U.round(n, decimals)
    local m = 10 ^ (decimals or 0)
    return math.floor(n * m + 0.5) / m
end

-- 'police' | { 'police', 'sheriff' } | { police = 2, sheriff = 0 }  ->  { police = 0|minGrade, ... }
function U.jobMap(jobs, minGrade)
    local map = {}
    if type(jobs) == 'string' then
        map[jobs] = minGrade or 0
    elseif type(jobs) == 'table' then
        for k, v in pairs(jobs) do
            if type(k) == 'number' then map[v] = minGrade or 0 else map[k] = tonumber(v) or 0 end
        end
    end
    return map
end

-- groups = { [name] = { grade, active } }: is one of them in `jobs` with a high enough grade?
function U.inGroups(groups, jobs, minGrade, requireActive)
    for name, need in pairs(U.jobMap(jobs, minGrade)) do
        local g = groups[name]
        if g and (g.grade or 0) >= need and (g.active or not requireActive) then return true end
    end
    return false
end

-- Awaits an async callback-style function: U.await(function(resolve) TriggerEvent('x', resolve) end)
function U.await(fn, timeoutMs)
    local p, done = promise.new(), false
    fn(function(...)
        if done then return end
        done = true
        p:resolve({ ... })
    end)
    if timeoutMs then
        SetTimeout(timeoutMs, function()
            if done then return end
            done = true
            p:resolve({})
        end)
    end
    return table.unpack(Citizen.Await(p))
end

function U.warn(msg, ...)
    print(('^3[egy_lib:%s] ' .. msg .. '^0'):format(GetCurrentResourceName(), ...))
end

Egy.utils = U
