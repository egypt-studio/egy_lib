-- Player & job (client). For UI decisions only: the server re-checks everything.
--   Egy.IsLoaded()            -> boolean
--   Egy.GetJob()              -> { name, label, grade, gradeName, isBoss, onDuty }
--   Egy.HasJob(jobs, minGrade, requireDuty)
--   Egy.IsDown()              dead or waiting for a medic, the way each framework marks it
--   Egy.OnJobChange(function(job) end)
--   Egy.OnPlayerLoaded(function() end)   /  Egy.OnPlayerUnload(function() end)
local U = Egy.utils
local fw = Egy.framework

local job = { name = 'unemployed', label = 'Unemployed', grade = 0, gradeName = '', isBoss = false, onDuty = false }
local loaded = false
local jobListeners, loadListeners, unloadListeners = {}, {}, {}

local function normalizeEsx(j)
    if not j then return end
    return {
        name = j.name, label = j.label, grade = tonumber(j.grade) or 0, gradeName = j.grade_name or '',
        isBoss = j.grade_name == 'boss', onDuty = j.onDuty == nil and true or j.onDuty == true,
    }
end

local function normalizeQb(j)
    if not j then return end
    return {
        name = j.name, label = j.label, grade = j.grade and tonumber(j.grade.level) or 0,
        gradeName = j.grade and j.grade.name or '', isBoss = j.isboss == true, onDuty = j.onduty == true,
    }
end

-- ox_core / ND_Core / vRP: several groups per character (same shape as Egy.GetGroups on the server)
local multiGroup = fw == 'ox' or fw == 'nd' or fw == 'vrp'
local groups = {}

local function readGroups()
    local out, ready = {}, false
    if fw == 'ox' then
        local ok, list = pcall(function() return exports.ox_core:CallPlayer('getGroups') end)
        local p = ok and exports.ox_core:GetPlayer()
        ready = p and p.charId ~= nil
        if ready then
            local active = exports.ox_core:CallPlayer('get', 'activeGroup')
            for name, grade in pairs(list or {}) do
                if tonumber(grade) and grade > 0 then
                    local info = GlobalState['group.' .. name] or {}
                    local grades = info.grades or {}
                    out[name] = { label = info.label or name, grade = grade, gradeLabel = grades[grade],
                        isJob = info.type == 'job', isBoss = #grades > 1 and grade == #grades, active = active == name }
                end
            end
        end
    elseif fw == 'nd' then
        local p = exports.ND_Core:getPlayer()
        ready = p ~= nil
        for name, g in pairs(p and p.groups or {}) do
            out[name] = { label = g.label or name, grade = tonumber(g.rank) or 0, gradeLabel = tostring(g.rankName or ''),
                isJob = g.isJob == true or p.job == name, isBoss = g.isBoss == true, active = true }
        end
    elseif fw == 'vrp' then
        local list = LocalPlayer.state['egy:groups']    -- set by egy_lib/resource/server/vrp.lua
        ready = list ~= nil
        for name, g in pairs(list or {}) do
            out[name] = { label = g.label, grade = 0, isJob = g.isJob, isBoss = false, active = true }
        end
    end
    groups = out
    local j
    for name, g in pairs(out) do
        if g.isJob and (not j or g.active) then
            j = { name = name, label = g.label, grade = g.grade, gradeName = g.gradeLabel or '', isBoss = g.isBoss, onDuty = g.active }
        end
    end
    return ready, j or { name = 'unemployed', label = 'Unemployed', grade = 0, gradeName = '', isBoss = false, onDuty = false }
end

local function setJob(newJob)
    if not newJob then return end
    job = newJob
    for _, cb in ipairs(jobListeners) do pcall(cb, job) end
end

local function setLoaded(value)
    loaded = value
    for _, cb in ipairs(value and loadListeners or unloadListeners) do pcall(cb) end
end

-- read current state (resource (re)started while the player is already in game)
local function readNow()
    if fw == 'esx' then
        local data = Egy.getCore().GetPlayerData()
        if data and data.job then job = normalizeEsx(data.job); loaded = true end
    elseif fw == 'qb' then
        local data = Egy.getCore().Functions.GetPlayerData()
        if data and data.job then job = normalizeQb(data.job); loaded = true end
    elseif fw == 'qbox' then
        local data = exports.qbx_core:GetPlayerData()
        if data and data.job then job = normalizeQb(data.job); loaded = true end
    elseif multiGroup then
        local ready, j = readGroups()
        if ready then job = j; loaded = true end
    end
end
readNow()

-- the framework's own handler for the same event may run after ours: read a moment later
local function refresh()
    SetTimeout(250, function()
        local ready, j = readGroups()
        if not ready then return end
        if not loaded then setLoaded(true) end
        setJob(j)
    end)
end

if fw == 'esx' then
    RegisterNetEvent('esx:playerLoaded', function(xPlayer)
        job = normalizeEsx(xPlayer.job) or job
        setLoaded(true)
        setJob(job)
    end)
    RegisterNetEvent('esx:onPlayerLogout', function() setLoaded(false) end)
    RegisterNetEvent('esx:setJob', function(j) setJob(normalizeEsx(j)) end)
elseif fw == 'qb' or fw == 'qbox' then
    RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
        readNow()
        setLoaded(true)
        setJob(job)
    end)
    RegisterNetEvent('QBCore:Client:OnPlayerUnload', function() setLoaded(false) end)
    RegisterNetEvent('QBCore:Client:OnJobUpdate', function(j) setJob(normalizeQb(j)) end)
    RegisterNetEvent('QBCore:Client:SetDuty', function(onDuty)
        job.onDuty = onDuty == true
        setJob(job)
    end)
elseif fw == 'ox' then
    AddEventHandler('ox:playerLoaded', refresh)
    AddEventHandler('ox:player:activeGroup', refresh)
    RegisterNetEvent('ox:setGroup', refresh)
    RegisterNetEvent('ox:playerLogout', function() setLoaded(false) end)
elseif fw == 'nd' then
    RegisterNetEvent('ND:characterLoaded', refresh)
    RegisterNetEvent('ND:updateCharacter', refresh)
    RegisterNetEvent('ND:characterUnloaded', function() setLoaded(false) end)
elseif fw == 'vrp' then
    AddStateBagChangeHandler('egy:groups', ('player:%s'):format(GetPlayerServerId(PlayerId())), refresh)
end

function Egy.IsLoaded() return loaded end
function Egy.GetJob() return job end

function Egy.HasJob(jobs, minGrade, requireDuty)
    if multiGroup then return U.inGroups(groups, jobs, minGrade, requireDuty) end
    local need = U.jobMap(jobs, minGrade)[job.name]
    if need == nil or job.grade < need then return false end
    if requireDuty and not job.onDuty then return false end
    return true
end

function Egy.IsDown()
    local ped = PlayerPedId()
    if IsEntityDead(ped) then return true end
    if fw == 'esx' then
        local data = Egy.getCore().GetPlayerData()
        return data ~= nil and data.dead == true
    elseif fw == 'qb' then
        local meta = (Egy.getCore().Functions.GetPlayerData() or {}).metadata or {}
        return meta.isdead == true or meta.inlaststand == true
    elseif fw == 'vrp' then
        return GetEntityHealth(ped) <= 120      -- vRP's coma_threshold
    end
    -- qbx_medical and ox_core: true or false. ND_Ambulance: 'knocked' or 'eliminated'
    local state = LocalPlayer.state.isDead
    return state ~= nil and state ~= false
end

function Egy.OnJobChange(cb) jobListeners[#jobListeners + 1] = cb end
function Egy.OnPlayerLoaded(cb) loadListeners[#loadListeners + 1] = cb end
function Egy.OnPlayerUnload(cb) unloadListeners[#unloadListeners + 1] = cb end
