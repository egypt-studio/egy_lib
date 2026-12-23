-- Player & job (server). Every function takes the player's server id.
--   Egy.GetRawPlayer(src)            framework object (xPlayer / QB Player) — avoid when you can
--   Egy.GetPlayer(src)               { source, identifier, name, job } or nil
--   Egy.GetIdentifier(src)           ESX identifier / QB citizenid
--   Egy.GetName(src)                 RP name
--   Egy.GetJob(src)                  { name, label, grade, gradeName, gradeLabel, isBoss, onDuty }
--   Egy.HasJob(src, jobs, minGrade, requireDuty)
--   Egy.GetSourceFromIdentifier(id)
--   Egy.GetPlayers()                 list of loaded player ids
local U = Egy.utils
local fw = Egy.framework

local UNEMPLOYED = { name = 'unemployed', label = 'Unemployed', grade = 0, gradeName = '', gradeLabel = '', isBoss = false, onDuty = false }

function Egy.GetRawPlayer(src)
    src = tonumber(src)
    if not src then return nil end
    if fw == 'esx' then
        return Egy.getCore().GetPlayerFromId(src)
    elseif fw == 'qb' then
        return Egy.getCore().Functions.GetPlayer(src)
    elseif fw == 'qbox' then
        return exports.qbx_core:GetPlayer(src)
    end
    return nil
end

function Egy.GetIdentifier(src)
    local p = Egy.GetRawPlayer(src)
    if not p then return nil end
    if fw == 'esx' then return p.identifier end
    return p.PlayerData.citizenid
end

function Egy.GetName(src)
    local p = Egy.GetRawPlayer(src)
    if not p then return GetPlayerName(src) or 'Unknown' end
    if fw == 'esx' then return p.getName() end
    local info = p.PlayerData.charinfo or {}
    return U.trim(('%s %s'):format(info.firstname or '', info.lastname or ''))
end

function Egy.GetJob(src)
    local p = Egy.GetRawPlayer(src)
    if not p then return UNEMPLOYED end
    if fw == 'esx' then
        local j = (p.getJob and p.getJob()) or p.job
        if not j then return UNEMPLOYED end
        return {
            name = j.name, label = j.label, grade = tonumber(j.grade) or 0,
            gradeName = j.grade_name or '', gradeLabel = j.grade_label or '',
            isBoss = j.grade_name == 'boss',
            onDuty = j.onDuty == nil and true or j.onDuty == true, -- older ESX has no duty: treat as on duty
        }
    end
    local j = p.PlayerData.job
    if not j then return UNEMPLOYED end
    return {
        name = j.name, label = j.label,
        grade = j.grade and tonumber(j.grade.level) or 0,
        gradeName = j.grade and j.grade.name or '', gradeLabel = j.grade and j.grade.name or '',
        isBoss = j.isboss == true,
        onDuty = j.onduty == true,
    }
end

--- jobs: 'police' | { 'police', 'sheriff' } | { police = 2, sheriff = 0 } (job = min grade)
function Egy.HasJob(src, jobs, minGrade, requireDuty)
    local job = Egy.GetJob(src)
    local need = U.jobMap(jobs, minGrade)[job.name]
    if need == nil then return false end
    if job.grade < need then return false end
    if requireDuty and not job.onDuty then return false end
    return true
end

function Egy.GetPlayer(src)
    local id = Egy.GetIdentifier(src)
    if not id then return nil end
    return { source = tonumber(src), identifier = id, name = Egy.GetName(src), job = Egy.GetJob(src) }
end

function Egy.GetSourceFromIdentifier(identifier)
    if fw == 'esx' then
        local p = Egy.getCore().GetPlayerFromIdentifier(identifier)
        return p and p.source
    elseif fw == 'qb' then
        local p = Egy.getCore().Functions.GetPlayerByCitizenId(identifier)
        return p and p.PlayerData.source
    elseif fw == 'qbox' then
        local p = exports.qbx_core:GetPlayerByCitizenId(identifier)
        return p and p.PlayerData.source
    end
end

--- Duty on / off. QBCore / Qbox only (ESX has no standard duty): returns false there.
function Egy.SetDuty(src, onDuty)
    local p = Egy.GetRawPlayer(src)
    if not p or fw == 'esx' or not p.Functions or not p.Functions.SetJobDuty then return false end
    p.Functions.SetJobDuty(onDuty == true)
    TriggerClientEvent('QBCore:Client:SetDuty', src, onDuty == true)
    return true
end

--- RP name from an identifier / citizenid, online or offline (oxmysql). nil when unknown.
local nameQueries = {
    esx  = 'SELECT `firstname`, `lastname` FROM `users` WHERE `identifier` = ? LIMIT 1',
    qb   = 'SELECT `charinfo` FROM `players` WHERE `citizenid` = ? LIMIT 1',
    qbox = 'SELECT `charinfo` FROM `players` WHERE `citizenid` = ? LIMIT 1',
}
function Egy.GetNameByIdentifier(identifier)
    if not identifier then return nil end
    local src = Egy.GetSourceFromIdentifier(identifier)
    if src then return Egy.GetName(src) end
    local q = nameQueries[fw]
    if not q then return nil end
    local p = promise.new()
    exports.oxmysql:query(q, { identifier }, function(rows) p:resolve(rows) end)
    local row = (Citizen.Await(p) or {})[1]
    if not row then return nil end
    if row.charinfo then
        local ok, info = pcall(json.decode, row.charinfo)
        if ok and info then return U.trim(('%s %s'):format(info.firstname or '', info.lastname or '')) end
        return nil
    end
    return U.trim(('%s %s'):format(row.firstname or '', row.lastname or ''))
end

function Egy.GetPlayers()
    local list = {}
    if fw == 'esx' then
        for _, src in ipairs(Egy.getCore().GetPlayers()) do list[#list + 1] = tonumber(src) end
    elseif fw == 'qb' then
        for _, src in ipairs(Egy.getCore().Functions.GetPlayers()) do list[#list + 1] = tonumber(src) end
    elseif fw == 'qbox' then
        for src in pairs(exports.qbx_core:GetQBPlayers()) do list[#list + 1] = tonumber(src) end
    else
        for _, src in ipairs(GetPlayers()) do list[#list + 1] = tonumber(src) end
    end
    return list
end

--- Players with one of the jobs (and on duty if requireDuty). Returns ids.
function Egy.GetPlayersWithJob(jobs, requireDuty)
    local out = {}
    for _, src in ipairs(Egy.GetPlayers()) do
        if Egy.HasJob(src, jobs, 0, requireDuty) then out[#out + 1] = src end
    end
    return out
end
