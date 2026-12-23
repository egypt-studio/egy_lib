-- egy_lib client runtime: owns the single NUI page and exposes the UI exports
-- that Egy.Notify / Egy.Progress / Egy.Confirm / Egy.Context / Egy.Input / Egy.ShowTextUI call.

local function send(action, data)
    SendNUIMessage({ action = action, data = data })
end

-- ── init ─────────────────────────────────────────────────────────────────────
CreateThread(function()
    Wait(500)
    send('init', {
        locale = GetConvar('egy:locale', 'en'),
        accent = GetConvar('egy:accent', ''),
        notify = { position = EgyConfig.Notify.position, max = EgyConfig.Notify.max, mergeWindow = EgyConfig.Notify.mergeWindow },
        textui = { position = EgyConfig.TextUI.position },
    })
end)

-- ── Notify ───────────────────────────────────────────────────────────────────
local typeAlias = { error = 'danger', inform = 'info', warn = 'warning', primary = 'info' }

local function Notify(data)
    if type(data) ~= 'table' then data = { title = tostring(data) } end
    local t = typeAlias[data.type] or data.type or 'info'
    local n = {
        title = tostring(data.title or data.description or data.message or ''),
        message = data.title and (data.message or data.description) or nil,
        type = t,
        duration = tonumber(data.duration) or EgyConfig.Notify.duration,
    }
    if n.title == '' then return end
    send('notify', n)
    if EgyConfig.Notify.sound then
        if t == 'danger' then
            PlaySoundFrontend(-1, 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        elseif t == 'success' then
            PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        end
    end
end
exports('Notify', Notify)
RegisterNetEvent('egy_lib:notify', Notify)

-- Framework notifications in the egy_lib style (README: "Framework notifications").
--   ESX:   the esx_notify bridge that ships with egy_lib calls ESXNotify, no edits needed
--   QB:    QBCore.Functions.Notify -> exports.egy_lib:QBNotify(text, texttype, length, icon)
--   Qbox:  client Notify -> exports.egy_lib:QbxNotify(...), server Notify -> TriggerClientEvent('egy_lib:qbxNotify', ...)
local function forward(data) if data then Notify(data) end end
exports('ESXNotify', function(nType, length, message, title) forward(EgyNotifyCompat.esx(nType, length, message, title)) end)
exports('QBNotify', function(text, nType, length) forward(EgyNotifyCompat.qb(text, nType, length)) end)
local function qbx(text, nType, duration, subTitle) forward(EgyNotifyCompat.qbx(text, nType, duration, subTitle)) end
exports('QbxNotify', qbx)
RegisterNetEvent('egy_lib:qbxNotify', qbx)

-- ── Progress ─────────────────────────────────────────────────────────────────
local progress

local function loadDict(dict)
    if HasAnimDictLoaded(dict) then return true end
    RequestAnimDict(dict)
    local timeout = GetGameTimer() + 3000
    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > timeout then return false end
        Wait(10)
    end
    return true
end

local function loadModel(model)
    if not IsModelInCdimage(model) then return false end
    if HasModelLoaded(model) then return true end
    RequestModel(model)
    local timeout = GetGameTimer() + 3000
    while not HasModelLoaded(model) do
        if GetGameTimer() > timeout then return false end
        Wait(10)
    end
    return true
end

local function xyz(v, dx, dy, dz)
    if type(v) == 'vector3' or type(v) == 'table' then
        return tonumber(v.x or v[1]) or dx, tonumber(v.y or v[2]) or dy, tonumber(v.z or v[3]) or dz
    end
    return dx, dy, dz
end

local liveProps = {}   -- every prop a progress bar holds right now (cleanup if egy_lib stops)

--- prop = { model, bone, pos, rot } or a list of them (max 3). Networked, so others see it.
local function spawnProps(ped, prop)
    local out = {}
    if type(prop) ~= 'table' then return out end
    local list = prop.model and { prop } or prop
    for i, p in ipairs(list) do
        if i > 3 then break end
        local model = type(p.model) == 'string' and joaat(p.model) or tonumber(p.model)
        if model and loadModel(model) then
            local c = GetEntityCoords(ped)
            local obj = CreateObject(model, c.x, c.y, c.z + 0.2, true, true, false)
            local px, py, pz = xyz(p.pos, 0.0, 0.0, 0.0)
            local rx, ry, rz = xyz(p.rot, 0.0, 0.0, 0.0)
            AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, tonumber(p.bone) or 60309), px, py, pz, rx, ry, rz,
                true, true, false, true, tonumber(p.rotOrder) or 0, true)
            SetModelAsNoLongerNeeded(model)
            out[#out + 1] = obj
            liveProps[obj] = true
        end
    end
    return out
end

local function removeProps(list)
    for _, obj in ipairs(list) do
        if DoesEntityExist(obj) then
            DetachEntity(obj, true, false)
            DeleteEntity(obj)
        end
        liveProps[obj] = nil
    end
end

local function disableControls(d)
    if not d then return end
    if d.move then
        DisableControlAction(0, 30, true); DisableControlAction(0, 31, true)
        DisableControlAction(0, 21, true); DisableControlAction(0, 22, true); DisableControlAction(0, 36, true)
    end
    if d.car then
        DisableControlAction(0, 63, true); DisableControlAction(0, 64, true)
        DisableControlAction(0, 71, true); DisableControlAction(0, 72, true); DisableControlAction(0, 75, true)
    end
    if d.combat then
        DisablePlayerFiring(PlayerId(), true)
        DisableControlAction(0, 24, true); DisableControlAction(0, 25, true)
        DisableControlAction(0, 140, true); DisableControlAction(0, 141, true); DisableControlAction(0, 142, true)
    end
    if d.mouse then
        DisableControlAction(0, 1, true); DisableControlAction(0, 2, true)
    end
end

--- Blocking. Returns true when it completed, false when cancelled / busy / dead.
local function Progress(data)
    if progress then return false end
    data = data or {}
    local duration = tonumber(data.duration) or 3000
    progress = { cancelled = false }

    local ped = PlayerPedId()
    local anim = data.anim
    if anim and anim.dict and loadDict(anim.dict) then
        TaskPlayAnim(ped, anim.dict, anim.clip, 3.0, 3.0, -1, anim.flag or 49, 0.0, false, false, false)
    elseif anim and anim.scenario then
        TaskStartScenarioInPlace(ped, anim.scenario, 0, true)
    end
    local props = spawnProps(ped, data.prop)

    send('progress', { label = data.label or '', duration = duration, canCancel = data.canCancel == true, key = 'X' })

    local finish = GetGameTimer() + duration
    while GetGameTimer() < finish do
        disableControls(data.disable)
        if data.canCancel and IsControlJustReleased(0, EgyConfig.Progress.cancelKey) then progress.cancelled = true end
        if IsEntityDead(ped) then progress.cancelled = true end
        if progress.cancelled then break end
        Wait(0)
    end

    if anim and anim.dict then
        StopAnimTask(ped, anim.dict, anim.clip, 1.0)
        RemoveAnimDict(anim.dict)
    elseif anim and anim.scenario then
        ClearPedTasks(ped)
    end
    removeProps(props)

    local ok = not progress.cancelled
    send('progressEnd', { cancelled = not ok })
    progress = nil
    return ok
end
exports('Progress', Progress)
exports('CancelProgress', function() if progress then progress.cancelled = true end end)
exports('IsProgressActive', function() return progress ~= nil end)

-- ── Modals: Confirm / Context / Input ───────────────────────────────────────
-- One at a time. Each call blocks the calling script until the player answers.
local modal   -- { kind, promise, owner }

local function openModal(kind, payload)
    if modal then return nil end
    modal = { kind = kind, promise = promise.new(), owner = GetInvokingResource() }
    SetNuiFocus(true, true)
    send(kind, payload)
    local result = Citizen.Await(modal.promise)
    modal = nil
    SetNuiFocus(false, false)
    return result
end

local function closeModal(value)
    if not modal then return end
    local p = modal.promise
    send('modalClose')
    p:resolve(value)
end

RegisterNUICallback('modal', function(data, cb)
    cb(1)
    if modal and type(data) == 'table' and data.kind == modal.kind then modal.promise:resolve({ value = data.value }) end
end)

--- Returns true for the confirm button, false for cancel / ESC / busy.
local function Confirm(data)
    data = type(data) == 'table' and data or {}
    local r = openModal('confirm', {
        title = tostring(data.title or ''),
        message = data.message and tostring(data.message) or nil,
        confirm = data.confirm and tostring(data.confirm) or nil,
        cancel = data.cancel and tostring(data.cancel) or nil,
        danger = data.danger == true,
    })
    return r ~= nil and r.value == true
end
exports('Confirm', Confirm)

--- menu: see EgyDialogs.context. Returns the picked option index, 0 for "back", nil when closed.
exports('Context', function(menu)
    local clean = EgyDialogs.context(menu)
    if not clean then return nil end
    local r = openModal('context', clean)
    return r and EgyDialogs.pick(clean, r.value) or nil
end)

--- spec: see EgyDialogs.input. Returns { [fieldIndex] = value } or nil when cancelled.
exports('Input', function(spec)
    local clean = EgyDialogs.input(spec)
    if not clean then return nil end
    local r = openModal('input', clean)
    return r and EgyDialogs.result(clean, r.value) or nil
end)

exports('IsModalOpen', function() return modal ~= nil end)
exports('CloseModal', function() closeModal(nil) end)

-- ── TextUI ───────────────────────────────────────────────────────────────────
local textOwner

exports('ShowTextUI', function(text, opts)
    textOwner = GetInvokingResource()
    send('textui', { text = tostring(text), key = opts and opts.key or 'E' })
end)
exports('HideTextUI', function()
    textOwner = nil
    send('textuiHide')
end)
exports('IsTextUIOpen', function() return textOwner ~= nil end)

-- A script stopped while its prompt / dialog was on screen: clean up.
AddEventHandler('onResourceStop', function(resource)
    if textOwner == resource then
        textOwner = nil
        send('textuiHide')
    end
    if modal and modal.owner == resource then closeModal(nil) end
    if resource == GetCurrentResourceName() and modal then
        SetNuiFocus(false, false)
    end
    if resource == GetCurrentResourceName() then
        for obj in pairs(liveProps) do if DoesEntityExist(obj) then DeleteEntity(obj) end end
    end
end)
