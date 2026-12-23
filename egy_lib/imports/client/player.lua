-- Player & job (client). For UI decisions only: the server re-checks everything.
--   Egy.IsLoaded()            -> boolean
--   Egy.GetJob()              -> { name, label, grade, gradeName, isBoss, onDuty }
--   Egy.HasJob(jobs, minGrade, requireDuty)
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
    end
end
readNow()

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
end

function Egy.IsLoaded() return loaded end
function Egy.GetJob() return job end

function Egy.HasJob(jobs, minGrade, requireDuty)
    local need = U.jobMap(jobs, minGrade)[job.name]
    if need == nil or job.grade < need then return false end
    if requireDuty and not job.onDuty then return false end
    return true
end

function Egy.OnJobChange(cb) jobListeners[#jobListeners + 1] = cb end
function Egy.OnPlayerLoaded(cb) loadListeners[#loadListeners + 1] = cb end
function Egy.OnPlayerUnload(cb) unloadListeners[#unloadListeners + 1] = cb end
