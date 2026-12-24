-- Player & job (server). Every function takes the player's server id.
--   Egy.GetRawPlayer(src)            framework object (xPlayer / QB Player) — avoid when you can
--   Egy.GetPlayer(src)               { source, identifier, name, job } or nil
--   Egy.GetIdentifier(src)           ESX identifier / QB citizenid / character id (ox, ND, vRP)
--   Egy.GetName(src)                 RP name
--   Egy.GetJob(src)                  { name, label, grade, gradeName, gradeLabel, isBoss, onDuty }
--   Egy.HasJob(src, jobs, minGrade, requireDuty)
--   Egy.GetSourceFromIdentifier(id)
--   Egy.GetPlayers()                 list of loaded player ids
--   Egy.GetGroups(src)               ox / ND / vRP: { [group] = { label, grade, isJob, isBoss, active } }
--   Egy.RegisterJob(name, { label, grades = { 'Pilot', ... } })   adds the job when it doesn't exist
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
    elseif fw == 'ox' then
        local p = exports.ox_core:GetPlayer(src)
        return p and p.charId and p or nil      -- no charId: still on the character screen
    elseif fw == 'nd' then
        return exports.ND_Core:getPlayer(src)
    elseif fw == 'vrp' then
        return exports.vrp:egyPlayer(src)
    end
    return nil
end

-- ox_core, ND_Core and vRP: a character can be in several groups at once
local multiGroup = fw == 'ox' or fw == 'nd' or fw == 'vrp'

local function oxGroupInfo(name) return GlobalState['group.' .. name] or {} end

local function groupsOf(src, p)
    local out = {}
    if fw == 'ox' then
        local active = exports.ox_core:CallPlayer(src, 'get', 'activeGroup')
        for name, grade in pairs(exports.ox_core:CallPlayer(src, 'getGroups') or {}) do
            local info = oxGroupInfo(name)
            local grades = info.grades or {}
            out[name] = { label = info.label or name, grade = grade, gradeLabel = grades[grade],
                isJob = info.type == 'job', isBoss = #grades > 1 and grade == #grades, active = active == name }
        end
    elseif fw == 'nd' then
        for name, g in pairs(p.groups or {}) do
            out[name] = { label = g.label or name, grade = tonumber(g.rank) or 0, gradeLabel = tostring(g.rankName or ''),
                isJob = g.isJob == true or p.job == name, isBoss = g.isBoss == true, active = true }
        end
    elseif fw == 'vrp' then
        for name, g in pairs(p.groups or {}) do
            out[name] = { label = g.label, grade = 0, isJob = g.isJob, isBoss = false, active = true }
        end
    end
    return out
end

function Egy.GetGroups(src)
    local p = multiGroup and Egy.GetRawPlayer(src)
    return p and groupsOf(tonumber(src), p) or {}
end

local function groupJob(name, g)
    return { name = name, label = g.label, grade = g.grade, gradeName = g.gradeLabel or '', gradeLabel = g.gradeLabel or '',
        isBoss = g.isBoss, onDuty = g.active }
end

function Egy.GetIdentifier(src)
    local p = Egy.GetRawPlayer(src)
    if not p then return nil end
    if fw == 'esx' then return p.identifier end
    if fw == 'nd' then return tostring(p.id) end
    if fw == 'ox' or fw == 'vrp' then return tostring(p.charId) end
    return p.PlayerData.citizenid
end

function Egy.GetName(src)
    local p = Egy.GetRawPlayer(src)
    if not p then return GetPlayerName(src) or 'Unknown' end
    if fw == 'esx' then return p.getName() end
    if fw == 'ox' then return exports.ox_core:CallPlayer(tonumber(src), 'get', 'name') or GetPlayerName(src) end
    if multiGroup then return U.trim(('%s %s'):format(p.firstname or '', p.lastname or '')) end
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
    if multiGroup then
        local found
        for name, g in pairs(groupsOf(tonumber(src), p)) do
            if g.isJob and (not found or g.active) then found = groupJob(name, g) end
        end
        return found or UNEMPLOYED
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
    if multiGroup then return U.inGroups(Egy.GetGroups(src), jobs, minGrade, requireDuty) end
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
    elseif fw == 'ox' then
        local p = exports.ox_core:GetPlayerFromCharId(tonumber(identifier))
        return p and p.source
    elseif fw == 'nd' then
        for src, p in pairs(exports.ND_Core:getPlayers()) do
            if tostring(p.id) == tostring(identifier) then return tonumber(src) end
        end
    elseif fw == 'vrp' then
        return exports.vrp:egySourceFromChar(identifier)
    end
end

--- Duty on / off. ND_Core, vRP and older ESX have none: returns false there.
--- group: ox_core only, which group goes on duty (default: the one Egy.GetJob returns).
function Egy.SetDuty(src, onDuty, group)
    local p = Egy.GetRawPlayer(src)
    if not p then return false end
    if fw == 'esx' then
        local j = (p.getJob and p.getJob()) or p.job
        if not j or type(j.onDuty) ~= 'boolean' or j.name == 'unemployed' then return false end
        p.setJob(j.name, j.grade, onDuty == true)
        return true
    elseif fw == 'ox' then
        group = group or Egy.GetJob(src).name
        if not Egy.GetGroups(src)[group] then return false end
        -- on duty = the active group
        return exports.ox_core:CallPlayer(tonumber(src), 'setActiveGroup', onDuty and group or nil) == true
    end
    if multiGroup or not p.Functions or not p.Functions.SetJobDuty then return false end
    p.Functions.SetJobDuty(onDuty == true)
    TriggerClientEvent('QBCore:Client:SetDuty', src, onDuty == true)
    return true
end

--- RP name from an identifier / citizenid, online or offline (oxmysql). nil when unknown.
local nameQueries = {
    esx  = 'SELECT `firstname`, `lastname` FROM `users` WHERE `identifier` = ? LIMIT 1',
    qb   = 'SELECT `charinfo` FROM `players` WHERE `citizenid` = ? LIMIT 1',
    qbox = 'SELECT `charinfo` FROM `players` WHERE `citizenid` = ? LIMIT 1',
    ox   = 'SELECT `firstName` AS firstname, `lastName` AS lastname FROM `characters` WHERE `charId` = ? LIMIT 1',
    nd   = 'SELECT `firstname`, `lastname` FROM `nd_characters` WHERE `charid` = ? LIMIT 1',
    vrp  = 'SELECT `firstname`, `name` AS lastname FROM `vrp_character_identities` WHERE `character_id` = ? LIMIT 1',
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
    elseif multiGroup then
        for _, src in ipairs(GetPlayers()) do
            if Egy.GetRawPlayer(src) then list[#list + 1] = tonumber(src) end
        end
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

-- ── job registration ─────────────────────────────────────────────────────────
local function waitFor(fn, ms)
    local timeout = GetGameTimer() + ms
    local v = fn()
    while not v and GetGameTimer() < timeout do Wait(250) v = fn() end
    return v
end

--- Adds a job the way the framework itself does it. Never changes a job that already exists.
--- Returns true when the job is there afterwards. Call it from a thread (it waits for the framework).
function Egy.RegisterJob(name, data)
    local label, titles = data.label or name, data.grades or { data.label or name }
    if fw == 'esx' then
        local ESX = Egy.getCore()
        local jobs = waitFor(function() local j = ESX.GetJobs and ESX.GetJobs() return j and next(j) and j end, 15000)
        if jobs and jobs[name] then return true end
        if not jobs or not ESX.CreateJob then
            U.warn('add the job "%s" to your database yourself (this ESX version has no ESX.CreateJob)', name)
            return false
        end
        local grades = {}
        for i, title in ipairs(titles) do
            grades[i] = { grade = i - 1, name = title:lower():gsub('%s+', '_'), label = title, salary = data.salary or 0 }
        end
        return ESX.CreateJob(name, label, grades) ~= false
    elseif fw == 'qb' or fw == 'qbox' then
        local grades = {}
        for i, title in ipairs(titles) do
            -- QBCore uses string keys, Qbox numbers
            grades[fw == 'qb' and tostring(i - 1) or i - 1] = { name = title, payment = data.salary or 0 }
        end
        local job = { label = label, defaultDuty = true, offDutyPay = false, grades = grades }
        if fw == 'qbox' then
            if exports.qbx_core:GetJob(name) then return true end
            return exports.qbx_core:CreateJob(name, job, false) == true
        end
        local ok, why = exports['qb-core']:AddJob(name, job)
        return ok == true or why == 'job_exists'
    elseif fw == 'ox' then
        if not waitFor(function() return GlobalState.groups end, 15000) then return false end
        if GlobalState['group.' .. name] then return true end
        local grades = {}
        for i, title in ipairs(titles) do grades[i] = { label = title } end
        -- ox_core 1.5.x saves a group with one grade, then stops with an error before loading it.
        -- The second call finds it saved and loads it.
        for _ = 1, 2 do
            local ok = pcall(function()
                exports.ox_core:CreateGroup({ name = name, label = label, type = 'job', grades = grades })
            end)
            if ok or GlobalState['group.' .. name] then break end
        end
        return GlobalState['group.' .. name] ~= nil
    elseif fw == 'vrp' then
        exports.vrp:egyRegisterJob(name, label)
        return true
    end
    return fw == 'nd'   -- ND_Core: any group name works, a nicer label goes in core:groups (ndcore.cfg)
end
