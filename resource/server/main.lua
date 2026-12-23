-- egy_lib server runtime: Discord log queue + startup report.
-- (init.lua is also loaded here, so egy_lib can print what it detected.)

-- ── vRP: load our adapter inside the vrp resource (see resource/server/vrp.lua) ─
if Egy.framework == 'vrp' then
    TriggerEvent('vRP:proxy', 'loadScript', { 'egy_lib', 'resource/server/vrp', n = 2 }, 'egy_lib', -1)
end

-- ── Discord logs ─────────────────────────────────────────────────────────────
-- Webhooks come ONLY from server convars (never from client files):
--   set egy:webhook "..."                 default
--   set egy:webhook:<category> "..."      e.g. egy:webhook:security
local queue = {}

local function webhookFor(category)
    local hook = GetConvar('egy:webhook:' .. category, '')
    if hook == '' then hook = GetConvar('egy:webhook', '') end
    return hook
end

local function str(v, max)
    v = tostring(v == nil and '-' or v)
    if #v > max then v = v:sub(1, max - 3) .. '...' end
    return v
end

local colors = { security = 15548997, money = 5763719, general = 3447003 }

exports('Log', function(resource, category, src, message, fields)
    category = category or 'general'
    local name = src and GetPlayerName(src)
    if EgyConfig.Log.printToConsole then
        print(('[egy:%s] [%s] %s%s'):format(category, resource or '?', name and (name .. ' (' .. src .. '): ') or '', tostring(message)))
    end

    local hook = webhookFor(category)
    if hook == '' then return end

    local embedFields = {}
    if src then
        embedFields[#embedFields + 1] = { name = 'Player', value = str(('%s (id %s)'):format(name or '?', src), 256), inline = true }
        embedFields[#embedFields + 1] = { name = 'License', value = str(GetPlayerIdentifierByType(src, 'license'), 256), inline = true }
    end
    for k, v in pairs(fields or {}) do
        if #embedFields >= 20 then break end
        embedFields[#embedFields + 1] = { name = str(k, 256), value = str(type(v) == 'table' and json.encode(v) or v, 1024), inline = true }
    end

    queue[#queue + 1] = {
        hook = hook,
        body = json.encode({
            username = EgyConfig.Log.username,
            avatar_url = EgyConfig.Log.avatar ~= '' and EgyConfig.Log.avatar or nil,
            embeds = { {
                title = str(('%s · %s'):format(resource or '?', category), 256),
                description = str(message, 2000),
                color = colors[category] or colors.general,
                fields = embedFields,
                timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
            } },
        }),
    }
end)

-- one request per second; on rate limit (429) the message is retried later
CreateThread(function()
    while true do
        Wait(1000)
        local item = table.remove(queue, 1)
        if item then
            PerformHttpRequest(item.hook, function(status)
                if status == 429 then table.insert(queue, 1, item) end
            end, 'POST', item.body, { ['Content-Type'] = 'application/json' })
        end
    end
end)

-- ── startup report ───────────────────────────────────────────────────────────
CreateThread(function()
    Wait(2000)
    local U = Egy.utils
    print(('^2[egy_lib %s]^0 framework: ^3%s^0 · inventory: ^3%s^0 · banking: ^3%s^0 · keys: ^3%s^0 · OneSync: ^3%s^0'):format(
        Egy.version,
        Egy.framework,
        Egy.inventory,
        Egy.framework == 'esx' and 'esx_addonaccount' or (U.firstStarted({ 'Renewed-Banking', 'qb-banking', 'qb-management' }) or 'none'),
        U.firstStarted({ 'qbx_vehiclekeys', 'qb-vehiclekeys', 'wasabi_carlock' }) or (Egy.framework == 'nd' and 'ND_Core') or 'none',
        GetConvar('onesync', 'off')
    ))
    if GetConvar('onesync', 'off') == 'off' then
        print('^3[egy_lib] OneSync is off: distance checks on the server (Egy.IsNear) cannot work and will pass.^0')
    end
end)
