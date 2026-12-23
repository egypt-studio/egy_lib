fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'egy_lib'
author 'Egypt Studio'
description 'Egypt Studio shared library: framework bridge (ESX / QBCore / Qbox) + UI (Notify, Progress, Confirm, TextUI) + security helpers'
version '0.1.0'

dependencies {
    'ox_lib',
    'oxmysql',
}

-- egy_lib's own runtime (the single NUI page + log queue)
shared_script 'config.lua'
client_script 'resource/client/main.lua'
server_scripts {
    'init.lua',                   -- egy_lib uses its own bridge for the startup report
    'resource/server/main.lua',
}

ui_page 'web/index.html'

files {
    -- loaded INTO each consumer resource by init.lua (must be listed to be readable on clients)
    'init.lua',
    'imports/**/*.lua',
    -- NUI
    'web/index.html',
    'web/app.js',
    'web/style.css',
    'web/kit/*.css',
    'locales/*.json',
}
