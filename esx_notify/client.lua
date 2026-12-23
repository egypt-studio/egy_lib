-- es_extended calls: exports['esx_notify']:Notify(type, length, message, title, position)
exports('Notify', function(nType, length, message, title, position)
    exports.egy_lib:ESXNotify(nType, length, message, title, position)
end)
