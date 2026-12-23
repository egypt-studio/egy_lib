-- Framework notifications -> egy_lib Notify data (no natives, so tests can load it).
-- Each function takes the framework's own arguments, in its own order:
--   ESX   exports['esx_notify']:Notify(type, length, message, title, position)
--   QB    QBCore.Functions.Notify(text, type, length, icon)        text = string or { text, caption }
--   Qbox  Notify(text, type, duration, subTitle, ...)              text = string or { text, caption }

EgyNotifyCompat = {}

local TYPES = {
    success = 'success', error = 'danger', danger = 'danger', warning = 'warning', warn = 'warning',
    info = 'info', inform = 'info', primary = 'info', police = 'info', ambulance = 'info',
}

-- GTA text codes (~r~ ~s~ ~h~ ~br~ …) are not HTML: turn them into plain text
local function plain(v)
    if v == nil then return nil end
    v = tostring(v):gsub('~br~', ' '):gsub('~n~', ' '):gsub('~[%a_]+~', '')
    v = v:gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')
    if v == '' then return nil end
    return v
end

local function duration(v)
    v = tonumber(v)
    if not v or v ~= v or v <= 0 or v == math.huge then return nil end
    return v
end

local function build(title, message, nType, length)
    title, message = plain(title), plain(message)
    if not title then title, message = message, nil end
    if not title then return nil end
    return { title = title, message = message, type = TYPES[nType] or 'info', duration = duration(length) }
end

local function textAndCaption(text)
    if type(text) == 'table' then return text.text, text.caption end
    return text, nil
end

function EgyNotifyCompat.esx(nType, length, message, title)
    -- esx_notify shows `title` above `message`; most calls send only a message
    if title ~= nil then return build(title, message, nType, length) end
    return build(message, nil, nType, length)
end

function EgyNotifyCompat.qb(text, nType, length)
    local t, caption = textAndCaption(text)
    return build(t, caption, nType, length)
end

function EgyNotifyCompat.qbx(text, nType, length, subTitle)
    local t, caption = textAndCaption(text)
    if caption == nil and subTitle ~= nil then caption = subTitle end
    return build(t, caption, nType, length)
end
