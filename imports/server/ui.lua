-- UI from the server: sends to one player's egy_lib NUI.
--   Egy.Notify(src, 'Saved')  or  Egy.Notify(src, { title, message, type, duration })
--   Egy.Notify(-1, {...}) for everyone
function Egy.Notify(src, data, nType)
    if type(data) ~= 'table' then
        data = { title = tostring(data), type = nType }
    end
    TriggerClientEvent('egy_lib:notify', src, data)
end
