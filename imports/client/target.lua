--[[
    Interaction targets (client). Adapters: ox_target · qb-target · fallback (ox_lib points + egy TextUI + E)

    Egy.AddBoxZone({
        name = 'cloakroom_mrpd',               -- unique per resource
        coords = vec3(452.6, -992.8, 30.6),
        size = vec3(1.5, 1.5, 2.0),            -- default 1.5 x 1.5 x 2
        rotation = 0.0,
        debug = false,
        options = {
            {
                label = 'Open cloak room',
                icon = 'fa-solid fa-shirt',
                distance = 2.0,
                jobs = { police = 0 },             -- optional, client-side filter only (server re-checks)
                canInteract = function(entity, distance, coords) return true end, -- optional
                onSelect = function(data) end,     -- data = { entity, coords, distance }
            },
        },
    }) -> id

    Egy.RemoveZone(id)
    Egy.AddLocalEntity(entity, options)  /  Egy.RemoveLocalEntity(entity)
    Egy.AddModel(models, options)        /  Egy.RemoveModel(models)

    Zones are owned by your resource: ox_target / qb-target / the fallback remove them when it stops.
]]
local U = Egy.utils

local function targetResource()
    local forced = GetConvar('egy:target', 'auto')
    if forced ~= 'auto' then return forced end
    return U.firstStarted({ 'ox_target', 'qb-target' }) or 'fallback'
end
local target = targetResource()

local function allowed(opt, entity, distance, coords)
    if opt.jobs and not Egy.HasJob(opt.jobs) then return false end
    if opt.canInteract and not opt.canInteract(entity, distance, coords) then return false end
    return true
end

local function maxDistance(options)
    local d = 0
    for _, o in ipairs(options) do d = math.max(d, o.distance or 2.0) end
    return d
end

-- ── ox_target ────────────────────────────────────────────────────────────────
local function toOx(options)
    local out = {}
    for i, opt in ipairs(options) do
        out[i] = {
            name = opt.name or (opt.label .. i),
            label = opt.label,
            icon = opt.icon,
            distance = opt.distance or 2.0,
            canInteract = function(entity, distance, coords) return allowed(opt, entity, distance, coords) end,
            onSelect = function(data)
                opt.onSelect({ entity = data.entity, coords = data.coords, distance = data.distance })
            end,
        }
    end
    return out
end

-- ── qb-target ────────────────────────────────────────────────────────────────
local function toQb(options)
    local out = {}
    for i, opt in ipairs(options) do
        out[i] = {
            icon = opt.icon,
            label = opt.label,
            canInteract = function(entity, distance) return allowed(opt, entity, distance) end,
            action = function(entity)
                opt.onSelect({ entity = entity, coords = entity and GetEntityCoords(entity) or nil })
            end,
        }
    end
    return { options = out, distance = maxDistance(options) }
end

-- ── fallback: ox_lib point + TextUI + E ─────────────────────────────────────
local fallbackPoints = {}
local active      -- the point that has the prompt; when two are in reach, the closest one gets it
local usedAt = -1000   -- one press of E is for one point only

local function release(point)
    if active ~= point then return end
    active = nil
    Egy.HideTextUI()
end

local function fallbackZone(id, data)
    if not lib or not lib.points then
        U.warn('target fallback needs ox_lib: add \'@ox_lib/init.lua\' to shared_scripts')
        return
    end
    local options = data.options
    local point = lib.points.new({
        coords = data.coords,
        distance = maxDistance(options),
    })
    local shown
    function point:nearby()
        local opt
        for _, o in ipairs(options) do
            if self.currentDistance <= (o.distance or 2.0) and allowed(o, nil, self.currentDistance, data.coords) then
                opt = o
                break
            end
        end
        if not opt then return release(self) end
        if active ~= self then
            if active and active.currentDistance <= self.currentDistance then return end
            active, shown = self, nil
        end
        if shown ~= opt then
            Egy.ShowTextUI(opt.label, { key = 'E' })
            shown = opt
        end
        if IsControlJustReleased(0, 38) and GetGameTimer() - usedAt > 200 then
            usedAt = GetGameTimer()
            release(self)
            opt.onSelect({ coords = data.coords, distance = self.currentDistance })
        end
    end
    function point:onExit() release(self) end
    fallbackPoints[id] = point
end

-- ── API ──────────────────────────────────────────────────────────────────────
local zoneCount = 0

-- ox_target and qb-target test the point you look at, often the floor: a zone that ends a few mm
-- above it never opens. Every zone reaches this much lower.
local FLOOR = 0.3

function Egy.AddBoxZone(data)
    zoneCount = zoneCount + 1
    local size = data.size or vec3(1.5, 1.5, 2.0)
    local name = ('%s:%s'):format(GetCurrentResourceName(), data.name or zoneCount)
    if target == 'ox_target' then
        return exports.ox_target:addBoxZone({
            -- 0.3 m lower than asked, see FLOOR
            name = name, coords = data.coords - vec3(0.0, 0.0, FLOOR / 2), size = size + vec3(0.0, 0.0, FLOOR), rotation = data.rotation or 0.0,
            debug = data.debug, options = toOx(data.options),
        })
    elseif target == 'qb-target' then
        -- qb-target wants the length (y) first, then the width (x)
        exports['qb-target']:AddBoxZone(name, data.coords, size.y, size.x, {
            name = name, heading = data.rotation or 0.0, debugPoly = data.debug,
            minZ = data.coords.z - size.z / 2 - FLOOR, maxZ = data.coords.z + size.z / 2,
        }, toQb(data.options))
        return name
    end
    fallbackZone(name, data)
    return name
end

function Egy.RemoveZone(id)
    if target == 'ox_target' then
        exports.ox_target:removeZone(id)
    elseif target == 'qb-target' then
        exports['qb-target']:RemoveZone(id)
    elseif fallbackPoints[id] then
        release(fallbackPoints[id])
        fallbackPoints[id]:remove()
        fallbackPoints[id] = nil
    end
end

function Egy.AddLocalEntity(entity, options)
    if target == 'ox_target' then
        exports.ox_target:addLocalEntity(entity, toOx(options))
    elseif target == 'qb-target' then
        exports['qb-target']:AddTargetEntity(entity, toQb(options))
    else
        -- fallback: a point that follows nothing; good enough for static peds / props
        fallbackZone('entity:' .. entity, { coords = GetEntityCoords(entity), options = options })
    end
end

function Egy.RemoveLocalEntity(entity)
    if target == 'ox_target' then
        exports.ox_target:removeLocalEntity(entity)
    elseif target == 'qb-target' then
        exports['qb-target']:RemoveTargetEntity(entity)
    else
        Egy.RemoveZone('entity:' .. entity)
    end
end

function Egy.AddModel(models, options)
    if target == 'ox_target' then
        exports.ox_target:addModel(models, toOx(options))
    elseif target == 'qb-target' then
        exports['qb-target']:AddTargetModel(models, toQb(options))
    else
        U.warn('AddModel needs ox_target or qb-target (no fallback for models)')
    end
end

function Egy.RemoveModel(models)
    if target == 'ox_target' then
        exports.ox_target:removeModel(models)
    elseif target == 'qb-target' then
        exports['qb-target']:RemoveTargetModel(models)
    end
end

Egy.target = target
