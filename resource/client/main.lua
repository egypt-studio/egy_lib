-- egy_lib client runtime: owns the single NUI page and exposes the UI exports
-- that Egy.Notify / Egy.Progress / Egy.Confirm / Egy.ShowTextUI call.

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

    local ok = not progress.cancelled
    send('progressEnd', { cancelled = not ok })
    progress = nil
    return ok
end
exports('Progress', Progress)
exports('CancelProgress', function() if progress then progress.cancelled = true end end)
exports('IsProgressActive', function() return progress ~= nil end)

-- ── Confirm ──────────────────────────────────────────────────────────────────
local confirmPromise

--- Blocking. Returns true for the confirm button, false for cancel / ESC.
local function Confirm(data)
    if confirmPromise then return false end
    confirmPromise = promise.new()
    SetNuiFocus(true, true)
    send('confirm', {
        title = data and data.title or '',
        message = data and data.message or nil,
        confirm = data and data.confirm or nil,
        cancel = data and data.cancel or nil,
        danger = data and data.danger == true,
    })
    local result = Citizen.Await(confirmPromise)
    confirmPromise = nil
    SetNuiFocus(false, false)
    return result == true
end
exports('Confirm', Confirm)

RegisterNUICallback('confirm', function(data, cb)
    cb(1)
    if confirmPromise then confirmPromise:resolve(data and data.value == true) end
end)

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
    if resource == GetCurrentResourceName() and confirmPromise then
        SetNuiFocus(false, false)
    end
end)
